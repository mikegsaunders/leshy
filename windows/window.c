#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dwmapi.h>
#include <stdbool.h>
#include <stdint.h>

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
