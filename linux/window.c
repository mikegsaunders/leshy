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

int leshy_offered(const char *offer, const char *wanted) {
    if (!bordered && strcmp(wanted, "zxdg_decoration_manager_v1") == 0) return 1;
    return strcmp(offer, wanted);
}

UiGpu *leshy_gpu(const UiSurface *surface, uint32_t width, uint32_t height, float scale) {
    UiGpu *gpu = ui_gpu_create(surface, width, height, scale);
    clear = gpu && surface && surface->kind == WAYLAND;
    if (clear) ui_gpu_enable_transparency(gpu);
    return gpu;
}
