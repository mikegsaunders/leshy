#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dwmapi.h>
#include <shellapi.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { EDGE = 6, UNUSED_KEY = 0xE8, BORDER_COLOUR = 34, NO_COLOUR = -2 };

static WNDPROC usual;
static bool sizing, from_left, from_top;
static POINT began;
static RECT was;
static SIZE least;

static int scaled(HWND window, int length) { return MulDiv(length, (int)GetDpiForWindow(window), 96); }

static bool framed(HWND window) { return (GetWindowLongPtrW(window, GWL_STYLE) & WS_THICKFRAME) != 0; }

static bool windows_key(void) { return ((GetKeyState(VK_LWIN) | GetKeyState(VK_RWIN)) & 0x8000) != 0; }

static void keep_start_menu_shut(void) {
    INPUT keys[2] = { { .type = INPUT_KEYBOARD }, { .type = INPUT_KEYBOARD } };
    keys[0].ki.wVk = keys[1].ki.wVk = UNUSED_KEY;
    keys[1].ki.dwFlags = KEYEVENTF_KEYUP;
    SendInput(2, keys, sizeof(INPUT));
}

static void keep_on_screen(HWND window, RECT *area) {
    UINT dpi = GetDpiForWindow(window);
    int padding = GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
    InflateRect(area, -(GetSystemMetricsForDpi(SM_CXFRAME, dpi) + padding), -(GetSystemMetricsForDpi(SM_CYFRAME, dpi) + padding));
}

static LRESULT part_at(HWND window, LPARAM at) {
    if (!framed(window) || IsZoomed(window)) return HTCLIENT;
    static const LRESULT parts[3][3] = {
        { HTTOPLEFT, HTTOP, HTTOPRIGHT },
        { HTLEFT, HTCLIENT, HTRIGHT },
        { HTBOTTOMLEFT, HTBOTTOM, HTBOTTOMRIGHT },
    };
    RECT area;
    GetWindowRect(window, &area);
    int x = (short)LOWORD(at), y = (short)HIWORD(at), edge = scaled(window, EDGE);
    int column = x < area.left + edge ? 0 : x >= area.right - edge ? 2 : 1;
    int row = y < area.top + edge ? 0 : y >= area.bottom - edge ? 2 : 1;
    return parts[row][column];
}

static void begin_sizing(HWND window) {
    MINMAXINFO limits = { 0 };
    SendMessageW(window, WM_GETMINMAXINFO, 0, (LPARAM)&limits);
    least = (SIZE){ limits.ptMinTrackSize.x, limits.ptMinTrackSize.y };
    GetCursorPos(&began);
    GetWindowRect(window, &was);
    from_left = began.x < (was.left + was.right) / 2;
    from_top = began.y < (was.top + was.bottom) / 2;
    sizing = true;
    SetCapture(window);
}

static void follow_pointer(HWND window) {
    POINT now;
    GetCursorPos(&now);
    LONG across = now.x - began.x, down = now.y - began.y;
    LONG wide = was.right - was.left + (from_left ? -across : across);
    LONG tall = was.bottom - was.top + (from_top ? -down : down);
    if (wide < least.cx) wide = least.cx;
    if (tall < least.cy) tall = least.cy;
    SetWindowPos(window, NULL, from_left ? was.right - wide : was.left, from_top ? was.bottom - tall : was.top, wide, tall, SWP_NOZORDER | SWP_NOACTIVATE);
}

static LRESULT CALLBACK bare(HWND window, UINT message, WPARAM what, LPARAM about) {
    switch (message) {
        case WM_NCCALCSIZE:
            if (IsZoomed(window) && framed(window)) keep_on_screen(window, what ? &((NCCALCSIZE_PARAMS *)about)->rgrc[0] : (RECT *)about);
            return 0;
        case WM_NCHITTEST:
            return part_at(window, about);
        case WM_LBUTTONDOWN:
            if (sizing) return 0;
            if (!windows_key() || !framed(window)) break;
            keep_start_menu_shut();
            ReleaseCapture();
            GetCursorPos(&began);
            SendMessageW(window, WM_NCLBUTTONDOWN, HTCAPTION, MAKELPARAM(began.x, began.y));
            return 0;
        case WM_RBUTTONDOWN:
            if (!windows_key() || !framed(window) || IsZoomed(window)) break;
            keep_start_menu_shut();
            begin_sizing(window);
            return 0;
        case WM_MOUSEMOVE:
            if (!sizing) break;
            follow_pointer(window);
            return 0;
        case WM_RBUTTONUP:
            if (!sizing) break;
            sizing = false;
            ReleaseCapture();
            return 0;
        case WM_CAPTURECHANGED:
            sizing = false;
            break;
    }
    return CallWindowProcW(usual, window, message, what, about);
}

static BOOL CALLBACK find(HWND window, LPARAM found) {
    DWORD owner = 0;
    GetWindowThreadProcessId(window, &owner);
    if (owner != GetCurrentProcessId() || !framed(window)) return TRUE;
    *(HWND *)found = window;
    return FALSE;
}

int32_t leshy_undress(void) {
    HWND window = NULL;
    EnumWindows(find, (LPARAM)&window);
    if (!window) return 0;
    COLORREF none = (COLORREF)NO_COLOUR;
    DwmSetWindowAttribute(window, BORDER_COLOUR, &none, sizeof(none));
    SetWindowLongPtrW(window, GWL_STYLE, GetWindowLongPtrW(window, GWL_STYLE) & ~(LONG_PTR)WS_SYSMENU);
    usual = (WNDPROC)GetWindowLongPtrW(window, GWLP_WNDPROC);
    SetWindowLongPtrW(window, GWLP_WNDPROC, (LONG_PTR)bare);
    SetWindowPos(window, NULL, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
    return 1;
}

enum { PREVIOUS_SCREEN, NEXT_SCREEN, CENTER, MOST_SCREENS = 16 };

typedef struct { RECT whole, room; } Shown;
typedef struct { Shown shown[MOST_SCREENS]; int count; } Screens;

static BOOL CALLBACK add_screen(HMONITOR monitor, HDC unused, LPRECT area, LPARAM to) {
    (void)unused; (void)area;
    Screens *screens = (Screens *)to;
    MONITORINFO about = { .cbSize = sizeof(about) };
    if (screens->count == MOST_SCREENS || !GetMonitorInfoW(monitor, &about)) return TRUE;
    int at = screens->count++;
    while (at > 0) {
        RECT before = screens->shown[at - 1].whole;
        if (before.left < about.rcMonitor.left || (before.left == about.rcMonitor.left && before.top <= about.rcMonitor.top)) break;
        screens->shown[at] = screens->shown[at - 1];
        at--;
    }
    screens->shown[at] = (Shown){ about.rcMonitor, about.rcWork };
    return TRUE;
}

int32_t leshy_put(int32_t place) {
    HWND window = NULL;
    EnumWindows(find, (LPARAM)&window);
    if (!window) return 0;
    Screens screens = { 0 };
    EnumDisplayMonitors(NULL, NULL, add_screen, (LPARAM)&screens);
    MONITORINFO here = { .cbSize = sizeof(here) };
    if (screens.count == 0 || !GetMonitorInfoW(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST), &here)) return 0;
    int at = 0;
    for (int i = 0; i < screens.count; i++) if (EqualRect(&screens.shown[i].whole, &here.rcMonitor)) at = i;
    bool moving = place == PREVIOUS_SCREEN || place == NEXT_SCREEN;
    if (moving && screens.count < 2) return 1;
    if (moving) at = (at + (place == NEXT_SCREEN ? 1 : screens.count - 1)) % screens.count;
    bool filled = IsZoomed(window);
    if (filled) ShowWindow(window, SW_RESTORE);
    RECT whole = screens.shown[at].whole, room = screens.shown[at].room, now;
    GetWindowRect(window, &now);
    int wide = moving ? now.right - now.left : MulDiv(whole.right - whole.left, place == CENTER ? 60 : 85, 100);
    int tall = moving ? now.bottom - now.top : MulDiv(whole.bottom - whole.top, 80, 100);
    if (wide > room.right - room.left) wide = room.right - room.left;
    if (tall > room.bottom - room.top) tall = room.bottom - room.top;
    int x = room.left + (room.right - room.left - wide) / 2, y = room.top + (room.bottom - room.top - tall) / 2;
    SetWindowPos(window, NULL, x, y, wide, tall, SWP_NOZORDER | SWP_NOACTIVATE);
    if (moving && filled) ShowWindow(window, SW_MAXIMIZE);
    return 1;
}

int32_t leshy_flash(void) {
    HWND window = NULL;
    EnumWindows(find, (LPARAM)&window);
    if (!window) return 0;
    FLASHWINFO how = { .cbSize = sizeof(how), .hwnd = window, .dwFlags = FLASHW_TRAY | FLASHW_TIMERNOFG };
    FlashWindowEx(&how);
    return 1;
}

enum { LARGEST_DROP = 1 << 20 };
static WNDPROC before_files;
static char *dropped;
static uint64_t dropped_length;

static void take_files(HDROP files) {
    if (!dropped) dropped = malloc(LARGEST_DROP);
    dropped_length = 0;
    UINT count = dropped ? DragQueryFileW(files, 0xffffffff, NULL, 0) : 0;
    for (UINT i = 0; i < count; i++) {
        UINT length = DragQueryFileW(files, i, NULL, 0);
        WCHAR *path = malloc((length + 1) * sizeof(WCHAR));
        if (!path) break;
        DragQueryFileW(files, i, path, length + 1);
        int room = LARGEST_DROP - (int)dropped_length - 1;
        int more = room > 0 ? WideCharToMultiByte(CP_UTF8, 0, path, (int)length, dropped + dropped_length, room, NULL, NULL) : 0;
        free(path);
        if (more <= 0) break;
        dropped_length += (uint64_t)more;
        dropped[dropped_length++] = '\n';
    }
    DragFinish(files);
}

static LRESULT CALLBACK catching(HWND window, UINT message, WPARAM what, LPARAM about) {
    if (message == WM_DROPFILES) {
        take_files((HDROP)what);
        return 0;
    }
    return CallWindowProcW(before_files, window, message, what, about);
}

int32_t leshy_catch_files(void) {
    HWND window = NULL;
    EnumWindows(find, (LPARAM)&window);
    if (!window) return 0;
    before_files = (WNDPROC)GetWindowLongPtrW(window, GWLP_WNDPROC);
    SetWindowLongPtrW(window, GWLP_WNDPROC, (LONG_PTR)catching);
    DragAcceptFiles(window, TRUE);
    return 1;
}

uint64_t leshy_dropped_size(void) { return dropped_length; }

uint64_t leshy_take_dropped(uint8_t *into, uint64_t room) {
    uint64_t length = dropped_length <= room ? dropped_length : 0;
    if (length) memcpy(into, dropped, length);
    dropped_length = 0;
    return length;
}
