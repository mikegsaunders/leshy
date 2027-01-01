#include <stdint.h>
#include <string.h>
#include <wayland-client.h>

static int32_t fingers;
static struct wl_pointer_listener heard;
static void (*told)(void *, struct wl_pointer *, uint32_t);

int32_t leshy_fingers(void) { return fingers; }

static void source(void *data, struct wl_pointer *pointer, uint32_t from) {
    fingers = from == WL_POINTER_AXIS_SOURCE_FINGER || from == WL_POINTER_AXIS_SOURCE_CONTINUOUS;
    if (told) told(data, pointer, from);
}

int leshy_listen(struct wl_proxy *proxy, void (**listener)(void), void *data) {
    if (strcmp(wl_proxy_get_class(proxy), "wl_pointer") != 0) return wl_proxy_add_listener(proxy, listener, data);
    memcpy(&heard, listener, sizeof(heard));
    told = heard.axis_source;
    heard.axis_source = source;
    return wl_proxy_add_listener(proxy, (void (**)(void))&heard, data);
}
