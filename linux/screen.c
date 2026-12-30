#include <stdint.h>
#include <string.h>
#include <wayland-client.h>

enum { MOST = 16, MAKE_OUTPUT = 1 };

typedef struct {
    struct wl_registry *registry;
    struct wl_proxy *manager;
    struct wl_output *screens[MOST];
    uint32_t count;
    int32_t across, down;
} Look;

static const struct wl_interface *sized_types[] = { NULL, NULL };
static const struct wl_message sized_asks[] = { { "destroy", "", NULL } };
static const struct wl_message sized_tells[] = {
    { "logical_position", "ii", sized_types }, { "logical_size", "ii", sized_types }, { "done", "", NULL },
};
static const struct wl_interface sized_interface = { "zxdg_output_v1", 1, 1, sized_asks, 3, sized_tells };
static const struct wl_interface *manager_types[] = { &sized_interface, &wl_output_interface };
static const struct wl_message manager_asks[] = { { "destroy", "", NULL }, { "get_xdg_output", "no", manager_types } };
static const struct wl_interface manager_interface = { "zxdg_output_manager_v1", 1, 2, manager_asks, 0, NULL };

static void placed(void *data, struct wl_proxy *screen, int32_t x, int32_t y) { (void)data; (void)screen; (void)x; (void)y; }
static void sized(void *data, struct wl_proxy *screen, int32_t across, int32_t down) {
    (void)screen;
    Look *look = data;
    look->across = across;
    look->down = down;
}
static void finished(void *data, struct wl_proxy *screen) { (void)data; (void)screen; }
static const struct {
    void (*placed)(void *, struct wl_proxy *, int32_t, int32_t);
    void (*sized)(void *, struct wl_proxy *, int32_t, int32_t);
    void (*finished)(void *, struct wl_proxy *);
} hears = { placed, sized, finished };

static void offered(void *data, struct wl_registry *registry, uint32_t name, const char *offer, uint32_t version) {
    (void)version;
    Look *look = data;
    if (strcmp(offer, "wl_output") == 0 && look->count < MOST) {
        struct wl_output *screen = wl_registry_bind(registry, name, &wl_output_interface, 1);
        if (screen) look->screens[look->count++] = screen;
    } else if (strcmp(offer, "zxdg_output_manager_v1") == 0 && !look->manager) {
        look->manager = wl_registry_bind(registry, name, &manager_interface, 1);
    }
}
static void withdrawn(void *data, struct wl_registry *registry, uint32_t name) { (void)data; (void)registry; (void)name; }
static const struct wl_registry_listener listens = { offered, withdrawn };

uint64_t leshy_screen(void) {
    Look look = { 0 };
    struct wl_display *desktop = wl_display_connect(NULL);
    if (!desktop) return 0;
    look.registry = wl_display_get_registry(desktop);
    if (look.registry) {
        wl_registry_add_listener(look.registry, &listens, &look);
        if (wl_display_roundtrip(desktop) >= 0 && look.manager && look.count > 0) {
            struct wl_proxy *first = wl_proxy_marshal_constructor(look.manager, MAKE_OUTPUT, &sized_interface, NULL, look.screens[0]);
            if (first) {
                wl_proxy_add_listener(first, (void (**)(void))(uintptr_t)&hears, &look);
                wl_display_roundtrip(desktop);
                wl_proxy_destroy(first);
            }
        }
        for (uint32_t i = 0; i < look.count; i++) wl_proxy_destroy((struct wl_proxy *)look.screens[i]);
        if (look.manager) wl_proxy_destroy(look.manager);
        wl_registry_destroy(look.registry);
    }
    wl_display_disconnect(desktop);
    if (look.across <= 0 || look.down <= 0) return 0;
    return (uint64_t)(uint32_t)look.across << 32 | (uint32_t)look.down;
}
