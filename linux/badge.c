#include <dlfcn.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct sd_bus sd_bus;

static struct {
    int (*open)(sd_bus **);
    int (*emit)(sd_bus *, const char *, const char *, const char *, const char *, ...);
    int (*flush)(sd_bus *);
    sd_bus *(*close)(sd_bus *);
} to;
static sd_bus *bus;

static bool ready(void) {
    if (to.close) return true;
    void *library = dlopen("libsystemd.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!library) return false;
    to.open = (typeof(to.open))dlsym(library, "sd_bus_open_user");
    to.emit = (typeof(to.emit))dlsym(library, "sd_bus_emit_signal");
    to.flush = (typeof(to.flush))dlsym(library, "sd_bus_flush");
    if (!to.open || !to.emit || !to.flush) return false;
    to.close = (typeof(to.close))dlsym(library, "sd_bus_close_unref");
    return to.close != NULL;
}

static bool tell(int waits) {
    if (!bus && to.open(&bus) < 0) { bus = NULL; return false; }
    int sent = to.emit(bus, "/org/leshy/Window", "com.canonical.Unity.LauncherEntry", "Update", "sa{sv}", "application://leshy.desktop",
        1, "urgent", "b", waits);
    if (sent >= 0 && to.flush(bus) >= 0) return true;
    bus = to.close(bus);
    return false;
}

int32_t leshy_badge(int32_t waits) { return ready() && (tell(waits) || tell(waits)); }
