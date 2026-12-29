#include <stdbool.h>
#include <stdint.h>
#include <string.h>

enum { WAYLAND = 1 };
typedef struct UiGpu UiGpu;
typedef struct { int kind; } UiSurface;

extern UiGpu *ui_gpu_create(const UiSurface *surface, uint32_t width, uint32_t height, float scale);
extern void ui_gpu_enable_transparency(UiGpu *gpu);

static bool bordered;
static bool clear;

void leshy_border(int32_t wanted) { bordered = wanted != 0; }
int32_t leshy_clear(void) { return clear; }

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
