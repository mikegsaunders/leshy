#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>

enum { AUTHENTICATE = 0, BUTTON = 2, POINT = 9, KEY = 10 };
static const struct wl_message asks[] = {
    { "authenticate", "ss", NULL }, { "pointer_motion", "ff", NULL }, { "button", "uu", NULL }, { "axis", "uf", NULL },
    { "touch_down", "uff", NULL }, { "touch_motion", "uff", NULL }, { "touch_up", "u", NULL }, { "touch_cancel", "", NULL },
    { "touch_frame", "", NULL }, { "pointer_motion_absolute", "3ff", NULL }, { "keyboard_key", "4uu", NULL },
};
static const struct wl_interface hand_interface = { "org_kde_kwin_fake_input", 4, 11, asks, 0, NULL };
static struct wl_proxy *hand;

static void offered(void *data, struct wl_registry *registry, uint32_t name, const char *offer, uint32_t version) {
    (void)data; (void)version;
    if (strcmp(offer, hand_interface.name) == 0) hand = wl_registry_bind(registry, name, &hand_interface, 4);
}
static void withdrawn(void *data, struct wl_registry *registry, uint32_t name) { (void)data; (void)registry; (void)name; }
static const struct wl_registry_listener listens = { offered, withdrawn };

int main(int count, char **words) {
    struct wl_display *desktop = wl_display_connect(NULL);
    if (!desktop) return 1;
    struct wl_registry *registry = wl_display_get_registry(desktop);
    wl_registry_add_listener(registry, &listens, NULL);
    wl_display_roundtrip(desktop);
    if (!hand) { fputs("no way to type here\n", stderr); return 2; }
    wl_proxy_marshal(hand, AUTHENTICATE, "tests", "tests");
    for (int i = 1; i < count; i++) {
        int first = 0, second = 0;
        if (sscanf(words[i], "@%d,%d", &first, &second) == 2) wl_proxy_marshal(hand, POINT, wl_fixed_from_int(first), wl_fixed_from_int(second));
        else if (sscanf(words[i], "+b%d", &first) == 1) wl_proxy_marshal(hand, BUTTON, first, 1);
        else if (sscanf(words[i], "-b%d", &first) == 1) wl_proxy_marshal(hand, BUTTON, first, 0);
        else if (words[i][0] == '+') wl_proxy_marshal(hand, KEY, atoi(words[i] + 1), 1);
        else if (words[i][0] == '-') wl_proxy_marshal(hand, KEY, atoi(words[i] + 1), 0);
        wl_display_roundtrip(desktop);
        usleep(40000);
    }
    wl_display_disconnect(desktop);
    return 0;
}
