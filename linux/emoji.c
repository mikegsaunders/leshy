#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <cairo/cairo-ft.h>
#include <fontconfig/fontconfig.h>
#include <hb.h>
#include <hb-ft.h>

enum { WIDE = 1024, MOST = 512, LONGEST = 48, NO_CLIP = -1 };
enum { RUN_CLIPPED = 0x40, RUN_BANDED = 0x08, RUN_ABOVE = 0x80, IMAGE_ABOVE = 4, IMAGE_CLIPPED = 32 };

typedef float Four __attribute__((vector_size(16)));
typedef float Two __attribute__((vector_size(8)));
typedef _Float16 Halves __attribute__((vector_size(8)));
typedef struct UiGpu UiGpu;
typedef struct { Four rect, clip, uv; Halves tint; uint32_t image, flags; } Picture;
typedef struct { Four rect, clip; uint32_t from, length; uint16_t size; uint8_t face, align, ink[4]; Two shift; float loose, fade; } Run;
typedef struct { char text[LONGEST]; uint32_t length, side; int x, y; } Drawn;
_Static_assert(sizeof(Picture) == 64 && sizeof(Run) == 64, "a picture and a run are laid out as Blood lays them out");

extern uint64_t ui_gpu_render_scene(UiGpu *, const void *, uint32_t, const void *, uint32_t, const Run *, uint32_t, const uint8_t *, uint64_t,
    const void *, uint32_t, const Picture *, uint32_t, const void *, uint32_t, float);
extern void ui_gpu_set_icon_run_prefix(UiGpu *, uint32_t);
extern void ui_gpu_resize(UiGpu *, uint32_t, uint32_t, float);
extern uint32_t ui_gpu_upload_image(UiGpu *, uint32_t, const uint8_t *, uint64_t, uint32_t, uint32_t);

#define CAIRO(use) use(cairo_create) use(cairo_destroy) use(cairo_set_scaled_font) use(cairo_show_glyphs) use(cairo_status) \
    use(cairo_font_options_create) use(cairo_font_options_destroy) use(cairo_image_surface_create) use(cairo_image_surface_get_data) \
    use(cairo_image_surface_get_stride) use(cairo_surface_flush) use(cairo_surface_destroy) use(cairo_scaled_font_create) \
    use(cairo_scaled_font_destroy) use(cairo_scaled_font_status) use(cairo_scaled_font_glyph_extents) use(cairo_font_face_destroy) \
    use(cairo_ft_font_face_create_for_pattern) use(cairo_ft_scaled_font_lock_face) use(cairo_ft_scaled_font_unlock_face)
#define HELD(name) typeof(&name) name;
#define FIND(name) if (!(to.name = (typeof(&name))dlsym(library, #name))) return false;
static struct { CAIRO(HELD) } to;

static cairo_font_face_t *font;
static uint8_t *sheet;
static uint32_t sheet_image;
static bool sheet_changed;
static Drawn drawn[MOST];
static uint32_t drawn_count;
static int next_x, next_y, row_height;
static uint32_t icons;
static float scale = 1;

static bool find_cairo(void) {
    void *library = dlopen("libcairo.so.2", RTLD_NOW | RTLD_LOCAL);
    if (!library) return false;
    CAIRO(FIND)
    return true;
}

int32_t leshy_emoji(void) {
    if (font) return 1;
    if (!to.cairo_create && !find_cairo()) return 0;
    FcPattern *wanted = FcNameParse((const FcChar8 *)"emoji:color=true:charset=1f600");
    if (!wanted) return 0;
    FcConfigSubstitute(NULL, wanted, FcMatchPattern);
    FcDefaultSubstitute(wanted);
    FcResult result;
    FcPattern *found = FcFontMatch(NULL, wanted, &result);
    FcBool colour = FcFalse;
    FcCharSet *letters = NULL;
    if (found && FcPatternGetBool(found, FC_COLOR, 0, &colour) == FcResultMatch && colour
        && FcPatternGetCharSet(found, FC_CHARSET, 0, &letters) == FcResultMatch && FcCharSetHasChar(letters, 0x1f600)) {
        font = to.cairo_ft_font_face_create_for_pattern(found);
        sheet = calloc(WIDE * WIDE, 4);
    }
    if (found) FcPatternDestroy(found);
    FcPatternDestroy(wanted);
    return font && sheet;
}

static cairo_scaled_font_t *font_at(double size) {
    cairo_matrix_t to_size = { size, 0, 0, size, 0, 0 }, plain = { 1, 0, 0, 1, 0, 0 };
    cairo_font_options_t *options = to.cairo_font_options_create();
    cairo_scaled_font_t *made = to.cairo_scaled_font_create(font, &to_size, &plain, options);
    to.cairo_font_options_destroy(options);
    if (to.cairo_scaled_font_status(made) == CAIRO_STATUS_SUCCESS) return made;
    to.cairo_scaled_font_destroy(made);
    return NULL;
}

static unsigned long glyph_of(cairo_scaled_font_t *sized, const char *text, uint32_t length) {
    FT_Face face = to.cairo_ft_scaled_font_lock_face(sized);
    if (!face) return 0;
    unsigned long glyph = 0;
    hb_font_t *shaping = hb_ft_font_create_referenced(face);
    hb_buffer_t *buffer = hb_buffer_create();
    hb_buffer_add_utf8(buffer, text, (int)length, 0, (int)length);
    hb_buffer_guess_segment_properties(buffer);
    hb_shape(shaping, buffer, NULL, 0);
    unsigned count = 0;
    const hb_glyph_info_t *glyphs = hb_buffer_get_glyph_infos(buffer, &count);
    if (count) glyph = glyphs[0].codepoint;
    hb_buffer_destroy(buffer);
    hb_font_destroy(shaping);
    to.cairo_ft_scaled_font_unlock_face(sized);
    return glyph;
}

static bool paint(const char *text, uint32_t length, int side, int left, int top) {
    cairo_scaled_font_t *sized = font_at(side);
    if (!sized) return false;
    cairo_glyph_t glyph = { glyph_of(sized, text, length), 0, 0 };
    cairo_text_extents_t size;
    to.cairo_scaled_font_glyph_extents(sized, &glyph, 1, &size);
    double widest = fmax(size.x_advance, fmax(size.width, size.height));
    to.cairo_scaled_font_destroy(sized);
    if (!glyph.index || !(widest > 0) || !(sized = font_at(side * side / widest))) return false;
    to.cairo_scaled_font_glyph_extents(sized, &glyph, 1, &size);
    glyph.x = (side - size.width) / 2 - size.x_bearing;
    glyph.y = (side - size.height) / 2 - size.y_bearing;
    cairo_surface_t *surface = to.cairo_image_surface_create(CAIRO_FORMAT_ARGB32, side, side);
    cairo_t *pen = to.cairo_create(surface);
    to.cairo_set_scaled_font(pen, sized);
    to.cairo_show_glyphs(pen, &glyph, 1);
    to.cairo_surface_flush(surface);
    const uint8_t *data = to.cairo_image_surface_get_data(surface);
    bool painted = data && to.cairo_status(pen) == CAIRO_STATUS_SUCCESS;
    for (int y = 0; painted && y < side; y++) {
        for (int x = 0; x < side; x++) {
            uint32_t dot;
            memcpy(&dot, data + (size_t)y * (size_t)to.cairo_image_surface_get_stride(surface) + (size_t)x * 4, 4);
            uint32_t solid = dot >> 24;
            uint8_t *into = sheet + ((size_t)(top + y) * WIDE + (size_t)(left + x)) * 4;
            for (int part = 0; part < 3; part++) {
                uint32_t light = (dot >> (16 - part * 8)) & 255;
                into[part] = solid ? (uint8_t)((light * 255 + solid / 2) / solid) : 0;
            }
            into[3] = (uint8_t)solid;
        }
    }
    to.cairo_destroy(pen);
    to.cairo_surface_destroy(surface);
    to.cairo_scaled_font_destroy(sized);
    return painted;
}

static void start_again(void) {
    memset(sheet, 0, WIDE * WIDE * 4);
    drawn_count = 0;
    next_x = next_y = row_height = 0;
}

static Drawn *find(const char *text, uint32_t length, int side) {
    for (uint32_t i = 0; i < drawn_count; i++) {
        if (drawn[i].length == length && drawn[i].side == (uint32_t)side && memcmp(drawn[i].text, text, length) == 0) return &drawn[i];
    }
    return NULL;
}

static bool draw(const char *text, uint32_t length, int side) {
    if (find(text, length, side)) return true;
    if (next_x + side + 1 > WIDE) {
        next_x = 0;
        next_y += row_height;
        row_height = 0;
    }
    if (drawn_count == MOST || next_y + side + 1 > WIDE) return false;
    Drawn *made = &drawn[drawn_count++];
    *made = (Drawn){ .length = length, .side = (uint32_t)side, .x = next_x, .y = next_y };
    memcpy(made->text, text, length);
    if (paint(text, length, side, next_x, next_y)) sheet_changed = true;
    else made->x = -1;
    next_x += side + 1;
    if (side + 1 > row_height) row_height = side + 1;
    return true;
}

static int side_of(const Run *run) {
    float side = fminf(run->rect[2], run->rect[3]) * scale;
    return side >= 4 && side <= 256 ? (int)roundf(side) : 0;
}

static bool is_ours(const Run *run, const uint8_t *text, uint64_t text_length) {
    return run->length > 0 && run->length <= LONGEST && (uint64_t)run->from + run->length <= text_length
        && (run->length > 1 || text[run->from] >= 128) && side_of(run) > 0;
}

static bool draw_all(const Run *runs, uint32_t count, const uint8_t *text, uint64_t text_length) {
    for (uint32_t i = 0; i < count; i++) {
        if (is_ours(&runs[i], text, text_length) && !draw((const char *)text + runs[i].from, runs[i].length, side_of(&runs[i]))) return false;
    }
    return true;
}

static Picture picture_of(const Run *run, const Drawn *at) {
    float side = (float)at->side / scale, solid = (float)run->ink[3] / 255;
    float x = roundf((run->rect[0] + (run->rect[2] - side) / 2) * scale) / scale;
    float y = roundf((run->rect[1] + (run->rect[3] - side) / 2) * scale) / scale;
    Picture picture = {
        .rect = { x, y, side, side }, .clip = run->clip,
        .uv = { (float)at->x / WIDE, (float)at->y / WIDE, (float)(at->x + (int)at->side) / WIDE, (float)(at->y + (int)at->side) / WIDE },
        .tint = { (_Float16)solid, (_Float16)solid, (_Float16)solid, (_Float16)solid },
        .image = sheet_image, .flags = run->align & RUN_ABOVE ? IMAGE_ABOVE : 0,
    };
    if (run->align & RUN_CLIPPED) {
        int32_t clip;
        uint32_t band;
        memcpy(&clip, &run->clip, 4);
        memcpy(&band, (const char *)&run->clip + 4, 4);
        picture.clip = (Four){ 0, 0, 0, 0 };
        if (clip != NO_CLIP) picture.flags |= IMAGE_CLIPPED | (uint32_t)clip << 16;
        if (run->align & RUN_BANDED) picture.flags |= (band & 255) << 8;
    }
    return picture;
}

void leshy_icons(UiGpu *gpu, uint32_t count) {
    icons = count;
    ui_gpu_set_icon_run_prefix(gpu, count);
}

void leshy_scale(float wanted) { if (wanted > 0) scale = wanted; }

void leshy_resize(UiGpu *gpu, uint32_t width, uint32_t height, float wanted) {
    leshy_scale(wanted);
    ui_gpu_resize(gpu, width, height, wanted);
}

uint64_t leshy_scene(UiGpu *gpu, const void *corners, uint32_t corner_count, const void *boxes, uint32_t box_count, const Run *runs, uint32_t run_count,
    const uint8_t *text, uint64_t text_length, const void *strokes, uint32_t stroke_count, const Picture *pictures, uint32_t picture_count,
    const void *clips, uint32_t clip_count, float sidebar) {
    uint32_t count = icons < run_count ? icons : run_count;
    icons = 0;
    Run *kept_runs = NULL;
    Picture *all = NULL;
    if (count && font && sheet && runs && text) {
        if (!draw_all(runs, count, text, text_length)) {
            start_again();
            draw_all(runs, count, text, text_length);
        }
        if (sheet_changed) {
            uint32_t image = ui_gpu_upload_image(gpu, sheet_image, sheet, WIDE * WIDE * 4, WIDE, WIDE);
            if (image) {
                sheet_image = image;
                sheet_changed = false;
            }
        }
        kept_runs = sheet_image ? aligned_alloc(16, run_count * sizeof(Run)) : NULL;
        all = kept_runs ? aligned_alloc(16, ((size_t)picture_count + count) * sizeof(Picture)) : NULL;
    }
    if (all) {
        memcpy(kept_runs, runs, run_count * sizeof(Run));
        if (picture_count) memcpy(all, pictures, picture_count * sizeof(Picture));
        for (uint32_t i = 0; i < count; i++) {
            const Drawn *at = is_ours(&runs[i], text, text_length) ? find((const char *)text + runs[i].from, runs[i].length, side_of(&runs[i])) : NULL;
            if (!at || at->x < 0) continue;
            all[picture_count++] = picture_of(&runs[i], at);
            kept_runs[i].length = 0;
        }
        runs = kept_runs;
        pictures = all;
    }
    uint64_t took = ui_gpu_render_scene(gpu, corners, corner_count, boxes, box_count, runs, run_count, text, text_length,
        strokes, stroke_count, pictures, picture_count, clips, clip_count, sidebar);
    free(kept_runs);
    free(all);
    return took;
}
