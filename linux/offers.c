#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

enum { MAKE_SOURCE, GET_DEVICE };
enum { SET_SELECTION };
enum { RECEIVE, LEAVE_OFFER };
enum { OFFER, LEAVE_SOURCE };
enum { REMEMBERED = 8, PATIENCE_MS = 500, LARGEST = 1 << 20 };

static const struct wl_interface source_kind, offer_kind, device_kind;
static const struct wl_interface *no_types[] = { NULL, NULL };
static const struct wl_interface *source_types[] = { &source_kind };
static const struct wl_interface *device_types[] = { &device_kind, &wl_seat_interface };
static const struct wl_interface *select_types[] = { &source_kind, NULL };
static const struct wl_interface *offer_types[] = { &offer_kind };
static const struct wl_message manager_asks[] = { { "create_source", "n", source_types }, { "get_device", "no", device_types }, { "destroy", "", NULL } };
static const struct wl_message device_asks[] = { { "set_selection", "?ou", select_types }, { "destroy", "", NULL } };
static const struct wl_message device_tells[] = { { "data_offer", "n", offer_types }, { "selection", "?o", offer_types } };
static const struct wl_message offer_asks[] = { { "receive", "sh", no_types }, { "destroy", "", NULL } };
static const struct wl_message offer_tells[] = { { "offer", "s", no_types } };
static const struct wl_message source_asks[] = { { "offer", "s", no_types }, { "destroy", "", NULL } };
static const struct wl_message source_tells[] = { { "send", "sh", no_types }, { "cancelled", "", NULL } };
static const struct wl_interface manager_kind = { "zwp_primary_selection_device_manager_v1", 1, 3, manager_asks, 0, NULL };
static const struct wl_interface device_kind = { "zwp_primary_selection_device_v1", 1, 2, device_asks, 2, device_tells };
static const struct wl_interface offer_kind = { "zwp_primary_selection_offer_v1", 1, 2, offer_asks, 1, offer_tells };
static const struct wl_interface source_kind = { "zwp_primary_selection_source_v1", 1, 2, source_asks, 2, source_tells };

static const char TEXT[] = "text/plain;charset=utf-8", FILES[] = "text/uri-list";

static struct wl_display *desktop;
static struct wl_seat *seat;
static struct wl_proxy *manager, *device, *chosen, *source;
static struct wl_proxy *has_text[REMEMBERED], *has_files[REMEMBERED];
static uint32_t serial;
static char *own;
static size_t own_length;
static char *dropped;
static uint64_t dropped_length;

static struct wl_registry_listener registry_heard;
static struct wl_keyboard_listener keyboard_heard;
static struct wl_data_device_listener device_heard;
static struct wl_data_offer_listener offer_heard;
static void (*told_global)(void *, struct wl_registry *, uint32_t, const char *, uint32_t);
static void (*told_key)(void *, struct wl_keyboard *, uint32_t, uint32_t, uint32_t, uint32_t);
static void (*told_offer)(void *, struct wl_data_device *, struct wl_data_offer *);
static void (*told_enter)(void *, struct wl_data_device *, uint32_t, struct wl_surface *, wl_fixed_t, wl_fixed_t, struct wl_data_offer *);
static void (*told_leave)(void *, struct wl_data_device *);
static void (*told_mime)(void *, struct wl_data_offer *, const char *);
static struct wl_data_offer *over;

struct wl_display *leshy_connect(const char *name) {
    desktop = wl_display_connect(name);
    return desktop;
}

void leshy_pressed(uint32_t with) { serial = with; }

static bool knows(struct wl_proxy **list, const void *one) {
    for (int i = 0; i < REMEMBERED; i++) if (one && list[i] == one) return true;
    return false;
}

static void forget(struct wl_proxy **list, const void *one) {
    for (int i = 0; i < REMEMBERED; i++) if (list[i] == one) list[i] = NULL;
}

static void note(struct wl_proxy **list, void *one) {
    if (knows(list, one)) return;
    memmove(list + 1, list, (REMEMBERED - 1) * sizeof(*list));
    list[0] = one;
}

static int64_t now_ms(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (int64_t)now.tv_sec * 1000 + now.tv_nsec / 1000000;
}

static size_t read_all(int from, char *into, size_t room) {
    int64_t until = now_ms() + PATIENCE_MS;
    size_t length = 0;
    while (length < room) {
        int64_t left = until - now_ms();
        struct pollfd ready = { .fd = from, .events = POLLIN };
        if (left <= 0 || poll(&ready, 1, (int)left) <= 0) return 0;
        ssize_t more = read(from, into + length, room - length);
        if (more == 0) return length;
        if (more < 0 && errno != EINTR && errno != EAGAIN) return 0;
        if (more > 0) length += (size_t)more;
    }
    return 0;
}

typedef struct { int to; size_t length; char text[]; } Parcel;

static void *hand_over(void *given) {
    Parcel *parcel = given;
    sigset_t quiet;
    sigemptyset(&quiet);
    sigaddset(&quiet, SIGPIPE);
    pthread_sigmask(SIG_BLOCK, &quiet, NULL);
    for (size_t done = 0; done < parcel->length;) {
        ssize_t more = write(parcel->to, parcel->text + done, parcel->length - done);
        if (more < 0 && errno == EINTR) continue;
        if (more <= 0) break;
        done += (size_t)more;
    }
    close(parcel->to);
    free(parcel);
    return NULL;
}

static void asked_for(void *data, struct wl_proxy *from, const char *kind, int32_t to) {
    (void)data; (void)kind;
    Parcel *parcel = from == source ? malloc(sizeof(Parcel) + own_length) : NULL;
    pthread_t helper;
    if (!parcel) { close(to); return; }
    int flags = fcntl(to, F_GETFL);
    if (flags >= 0) fcntl(to, F_SETFL, flags & ~O_NONBLOCK);
    parcel->to = to;
    parcel->length = own_length;
    memcpy(parcel->text, own, own_length);
    if (pthread_create(&helper, NULL, hand_over, parcel) != 0) { close(to); free(parcel); return; }
    pthread_detach(helper);
}

static void drop_source(struct wl_proxy *gone) {
    wl_proxy_marshal(gone, LEAVE_SOURCE);
    wl_proxy_destroy(gone);
}

static void replaced(void *data, struct wl_proxy *gone) {
    (void)data;
    if (gone == source) source = NULL;
    drop_source(gone);
}
static const struct { void (*send)(void *, struct wl_proxy *, const char *, int32_t); void (*cancelled)(void *, struct wl_proxy *); } source_hears = { asked_for, replaced };

static void offers_kind(void *data, struct wl_proxy *offer, const char *kind) {
    (void)data;
    if (strcmp(kind, TEXT) == 0) note(has_text, offer);
}
static const struct { void (*offer)(void *, struct wl_proxy *, const char *); } offer_hears = { offers_kind };

static void new_offer(void *data, struct wl_proxy *from, struct wl_proxy *offer) {
    (void)data; (void)from;
    if (!offer) return;
    forget(has_text, offer);
    wl_proxy_add_listener(offer, (void (**)(void))&offer_hears, NULL);
}

static void selected(void *data, struct wl_proxy *from, struct wl_proxy *offer) {
    (void)data; (void)from;
    if (chosen && chosen != offer) {
        forget(has_text, chosen);
        wl_proxy_marshal(chosen, LEAVE_OFFER);
        wl_proxy_destroy(chosen);
    }
    chosen = offer;
}
static const struct { void (*data_offer)(void *, struct wl_proxy *, struct wl_proxy *); void (*selection)(void *, struct wl_proxy *, struct wl_proxy *); } device_hears = { new_offer, selected };

static void find_device(void) {
    if (device || !manager || !seat) return;
    device = wl_proxy_marshal_constructor(manager, GET_DEVICE, &device_kind, NULL, seat);
    if (device) wl_proxy_add_listener(device, (void (**)(void))&device_hears, NULL);
}

int32_t leshy_offer(const uint8_t *text, uint64_t length) {
    if (!device || serial == 0 || length == 0 || length > LARGEST) return 0;
    char *copy = malloc(length);
    struct wl_proxy *fresh = copy ? wl_proxy_marshal_constructor(manager, MAKE_SOURCE, &source_kind, NULL) : NULL;
    if (!fresh) { free(copy); return 0; }
    memcpy(copy, text, length);
    free(own);
    own = copy;
    own_length = length;
    struct wl_proxy *before = source;
    source = fresh;
    wl_proxy_add_listener(fresh, (void (**)(void))&source_hears, NULL);
    const char *kinds[] = { TEXT, "text/plain", "UTF8_STRING", "STRING", "TEXT" };
    for (size_t i = 0; i < sizeof(kinds) / sizeof(*kinds); i++) wl_proxy_marshal(fresh, OFFER, kinds[i]);
    wl_proxy_marshal(device, SET_SELECTION, fresh, serial);
    if (before) drop_source(before);
    wl_display_flush(desktop);
    return 1;
}

int64_t leshy_offered_text(uint8_t *into, uint64_t room) {
    if (!device) return -1;
    if (source) {
        if (own_length > room) return 0;
        memcpy(into, own, own_length);
        return (int64_t)own_length;
    }
    int ends[2];
    if (!chosen || !knows(has_text, chosen) || pipe2(ends, O_CLOEXEC) != 0) return 0;
    wl_proxy_marshal(chosen, RECEIVE, TEXT, ends[1]);
    wl_display_flush(desktop);
    close(ends[1]);
    size_t length = read_all(ends[0], (char *)into, room);
    close(ends[0]);
    return (int64_t)length;
}

uint64_t leshy_dropped_size(void) { return dropped_length; }

uint64_t leshy_take_dropped(uint8_t *into, uint64_t room) {
    uint64_t length = dropped_length <= room ? dropped_length : 0;
    if (length) memcpy(into, dropped, length);
    dropped_length = 0;
    return length;
}

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *offer, uint32_t version) {
    told_global(data, registry, name, offer, version);
    if (!manager && strcmp(offer, manager_kind.name) == 0) manager = wl_registry_bind(registry, name, &manager_kind, 1);
    find_device();
}

static void key(void *data, struct wl_keyboard *keyboard, uint32_t with, uint32_t when, uint32_t which, uint32_t state) {
    serial = with;
    if (told_key) told_key(data, keyboard, with, when, which, state);
}

static void data_offer(void *data, struct wl_data_device *from, struct wl_data_offer *offer) {
    forget(has_files, offer);
    if (told_offer) told_offer(data, from, offer);
}

static void mime(void *data, struct wl_data_offer *offer, const char *kind) {
    if (strcmp(kind, FILES) == 0) note(has_files, (struct wl_proxy *)offer);
    if (told_mime) told_mime(data, offer, kind);
}

static void enter(void *data, struct wl_data_device *from, uint32_t with, struct wl_surface *surface, wl_fixed_t x, wl_fixed_t y, struct wl_data_offer *offer) {
    if (told_enter) told_enter(data, from, with, surface, x, y, offer);
    over = knows(has_files, offer) ? offer : NULL;
    if (over) wl_data_offer_accept(over, with, FILES);
}

static void leave(void *data, struct wl_data_device *from) {
    over = NULL;
    if (told_leave) told_leave(data, from);
}

static void drop(void *data, struct wl_data_device *from) {
    int ends[2];
    if (over && pipe2(ends, O_CLOEXEC) == 0) {
        if (!dropped) dropped = malloc(LARGEST);
        wl_data_offer_receive(over, FILES, ends[1]);
        wl_display_flush(desktop);
        close(ends[1]);
        dropped_length = dropped ? read_all(ends[0], dropped, LARGEST) : 0;
        close(ends[0]);
    }
    leave(data, from);
}

int leshy_listen_too(struct wl_proxy *proxy, void (**listener)(void), void *data) {
    const char *kind = wl_proxy_get_class(proxy);
    if (strcmp(kind, "wl_registry") == 0) {
        memcpy(&registry_heard, listener, sizeof(registry_heard));
        told_global = registry_heard.global;
        registry_heard.global = global;
        listener = (void (**)(void))&registry_heard;
    } else if (strcmp(kind, "wl_seat") == 0) {
        seat = (struct wl_seat *)proxy;
        find_device();
    } else if (strcmp(kind, "wl_keyboard") == 0) {
        memcpy(&keyboard_heard, listener, sizeof(keyboard_heard));
        told_key = keyboard_heard.key;
        keyboard_heard.key = key;
        listener = (void (**)(void))&keyboard_heard;
    } else if (strcmp(kind, "wl_data_device") == 0) {
        memcpy(&device_heard, listener, sizeof(device_heard));
        told_offer = device_heard.data_offer;
        told_enter = device_heard.enter;
        told_leave = device_heard.leave;
        device_heard.data_offer = data_offer;
        device_heard.enter = enter;
        device_heard.leave = leave;
        device_heard.drop = drop;
        listener = (void (**)(void))&device_heard;
    } else if (strcmp(kind, "wl_data_offer") == 0) {
        memcpy(&offer_heard, listener, sizeof(offer_heard));
        told_mime = offer_heard.offer;
        offer_heard.offer = mime;
        listener = (void (**)(void))&offer_heard;
    }
    return wl_proxy_add_listener(proxy, listener, data);
}
