#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <math.h>
#include <fontconfig/fontconfig.h>
#include <webgpu/webgpu.h>

enum { WAYLAND = 1 };
typedef struct UiGpu UiGpu;
typedef struct { int kind; } UiSurface;

extern UiGpu *ui_gpu_create(const UiSurface *surface, uint32_t width, uint32_t height, float scale);
extern void leshy_scale(float scale);
extern void ui_gpu_enable_transparency(UiGpu *gpu);

static bool bordered;
static bool clear;
static WGPUColor ground;

static double light_of(uint32_t part) {
    double shade = (part & 255u) / 255.0;
    return shade <= 0.04045 ? shade / 12.92 : pow((shade + 0.055) / 1.055, 2.4);
}

void leshy_border(int32_t wanted) { bordered = wanted != 0; }
int32_t leshy_clear(void) { return clear; }

void leshy_ground(uint32_t colour, float strength) {
    ground = (WGPUColor){ light_of(colour >> 16) * strength, light_of(colour >> 8) * strength, light_of(colour) * strength, strength };
}

WGPURenderPassEncoder leshy_begin(WGPUCommandEncoder encoder, const WGPURenderPassDescriptor *wanted) {
    WGPURenderPassColorAttachment first = wanted->colorAttachments[0];
    WGPURenderPassDescriptor pass = *wanted;
    first.clearValue = ground;
    pass.colorAttachments = &first;
    return wgpuCommandEncoderBeginRenderPass(encoder, &pass);
}

int32_t leshy_has_letter(uint32_t letter) {
    FcPattern *wanted = FcPatternCreate();
    FcCharSet *letters = FcCharSetCreate();
    FcObjectSet *told = FcObjectSetBuild(FC_FAMILY, (char *)0);
    int32_t found = 0;
    if (wanted && letters && told && FcCharSetAddChar(letters, letter) && FcPatternAddCharSet(wanted, FC_CHARSET, letters)) {
        FcFontSet *fonts = FcFontList(NULL, wanted, told);
        if (fonts) {
            found = fonts->nfont > 0;
            FcFontSetDestroy(fonts);
        }
    }
    if (told) FcObjectSetDestroy(told);
    if (letters) FcCharSetDestroy(letters);
    if (wanted) FcPatternDestroy(wanted);
    return found;
}

uint64_t leshy_slanted(const uint8_t *family, uint64_t length, int32_t bold, uint8_t *into, uint64_t room) {
    char name[256];
    if (length == 0 || length >= sizeof(name)) return 0;
    memcpy(name, family, length);
    name[length] = 0;
    FcPattern *wanted = FcPatternCreate();
    if (!wanted) return 0;
    FcPatternAddString(wanted, FC_FAMILY, (const FcChar8 *)name);
    FcPatternAddInteger(wanted, FC_SLANT, FC_SLANT_ITALIC);
    FcPatternAddInteger(wanted, FC_WEIGHT, bold ? FC_WEIGHT_BOLD : FC_WEIGHT_REGULAR);
    FcConfigSubstitute(NULL, wanted, FcMatchPattern);
    FcDefaultSubstitute(wanted);
    FcResult result;
    FcPattern *found = FcFontMatch(NULL, wanted, &result);
    FcChar8 *file = NULL, *called = NULL;
    int slant = 0, part = 0;
    bool same = false;
    uint64_t written = 0;
    if (found && FcPatternGetInteger(found, FC_SLANT, 0, &slant) == FcResultMatch && slant != FC_SLANT_ROMAN
        && FcPatternGetString(found, FC_FILE, 0, &file) == FcResultMatch) {
        for (int i = 0; !same && FcPatternGetString(found, FC_FAMILY, i, &called) == FcResultMatch; i++) same = FcStrCmpIgnoreCase(called, (const FcChar8 *)name) == 0;
        FcPatternGetInteger(found, FC_INDEX, 0, &part);
        size_t long_enough = strlen((const char *)file);
        if (same && part == 0 && long_enough <= room) {
            memcpy(into, file, long_enough);
            written = long_enough;
        }
    }
    if (found) FcPatternDestroy(found);
    FcPatternDestroy(wanted);
    return written;
}

int leshy_offered(const char *offer, const char *wanted) {
    if (!bordered && strcmp(wanted, "zxdg_decoration_manager_v1") == 0) return 1;
    return strcmp(offer, wanted);
}

UiGpu *leshy_gpu(const UiSurface *surface, uint32_t width, uint32_t height, float scale) {
    UiGpu *gpu = ui_gpu_create(surface, width, height, scale);
    leshy_scale(scale);
    clear = gpu && surface && surface->kind == WAYLAND;
    if (clear) ui_gpu_enable_transparency(gpu);
    return gpu;
}
