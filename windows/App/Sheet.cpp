#include "Sheet.h"

static const wchar_t* className = L"KudzuPlants";

void Sheet::prepare() {
    WNDCLASSW c{};
    c.lpfnWndProc = DefWindowProcW;
    c.hInstance = GetModuleHandleW(nullptr);
    c.lpszClassName = className;
    RegisterClassW(&c);
}

Sheet::~Sheet() {
    if (window && IsWindow(window)) DestroyWindow(window);
}

bool Sheet::make(HWND newHost) {
    if (window && IsWindow(window)) DestroyWindow(window);
    shown.clear();
    frame = {};
    host = newHost;
    // Transparent to the mouse, never active, and not in the taskbar or Alt+Tab.
    window = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW, className, L"",
                             WS_POPUP, 0, 0, 0, 0, host, nullptr, GetModuleHandleW(nullptr), nullptr);
    if (!window) { note(L"no window: %u", GetLastError()); return false; }
    // Being owned by Explorer's window ties our input to Explorer's, so that if we ever hung, the desktop would
    // stop taking clicks. We take no input at all, so untie them again.
    DWORD ours = GetCurrentThreadId(), theirs = GetWindowThreadProcessId(host, nullptr);
    BOOL one = AttachThreadInput(ours, theirs, FALSE), other = AttachThreadInput(theirs, ours, FALSE);
    note(L"input untied: %d %d", one, other);
    return window != nullptr;
}

/// Puts `p` on top of what's there. Both have their colours multiplied by alpha.
static void lay(const PlantPicture& p, uint8_t* to, const RECT& frame, const RECT& part) {
    RECT r, own = p.frame();
    if (!IntersectRect(&r, &own, &part)) return;
    int stride = width(frame) * 4;
    for (int y = r.top; y < r.bottom; y++) {
        const uint8_t* s = p.bgra->data() + (static_cast<size_t>(y - p.at.y) * p.side + r.left - p.at.x) * 4;
        uint8_t* d = to + static_cast<size_t>(y - frame.top) * stride + (r.left - frame.left) * 4;
        for (int x = r.left; x < r.right; x++, s += 4, d += 4) {
            int left = 255 - s[3];
            if (left == 255) continue;
            for (int c = 0; c < 4; c++) d[c] = static_cast<uint8_t>(s[c] + (d[c] * left + 127) / 255);
        }
    }
}

void Sheet::show(const std::vector<PlantPicture>& plants, HWND newHost) {
    if ((!window || !IsWindow(window) || newHost != host) && (plants.empty() || !make(newHost))) return;
    if (plants == shown) return;

    RECT all{}, dirty{};
    for (auto& p : plants) { RECT f = p.frame(), sum; UnionRect(&sum, &all, &f); all = sum; }
    if (IsRectEmpty(&all)) { ShowWindow(window, SW_HIDE); shown.clear(); frame = {}; return; }
    bool same = EqualRect(&all, &frame);
    if (same) {
        auto changed = [&](const std::vector<PlantPicture>& a, const std::vector<PlantPicture>& b) {
            for (auto& p : a) if (std::find(b.begin(), b.end(), p) == b.end()) { RECT f = p.frame(), sum; UnionRect(&sum, &dirty, &f); dirty = sum; }
        };
        changed(plants, shown);
        changed(shown, plants);
    } else dirty = all;

    HDC screen = GetDC(nullptr), dc = CreateCompatibleDC(screen);
    BITMAPINFO info{};
    info.bmiHeader = {sizeof(BITMAPINFOHEADER), width(all), -height(all), 1, 32, BI_RGB};
    void* bits = nullptr;
    HBITMAP bitmap = CreateDIBSection(dc, &info, DIB_RGB_COLORS, &bits, nullptr, 0);
    if (bitmap) {
        HGDIOBJ before = SelectObject(dc, bitmap);
        for (auto& p : plants) lay(p, static_cast<uint8_t*>(bits), all, dirty);
        GdiFlush();
        POINT from{}, at{all.left, all.top};
        SIZE size{width(all), height(all)};
        BLENDFUNCTION blend{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
        RECT part = dirty;
        OffsetRect(&part, -all.left, -all.top);
        UPDATELAYEREDWINDOWINFO u{sizeof u};
        u.psize = &size;
        u.hdcSrc = dc;
        u.pptSrc = &from;
        u.pblend = &blend;
        u.dwFlags = ULW_ALPHA;
        u.prcDirty = same ? &part : nullptr;
        if (!same) SetWindowPos(window, HWND_BOTTOM, at.x, at.y, size.cx, size.cy, SWP_NOACTIVATE | SWP_NOREDRAW);
        if (!UpdateLayeredWindowIndirect(window, &u)) note(L"picture refused: %u", GetLastError());
        if (!IsWindowVisible(window)) ShowWindow(window, SW_SHOWNOACTIVATE);
        SelectObject(dc, before);
        DeleteObject(bitmap);
    }
    DeleteDC(dc);
    ReleaseDC(nullptr, screen);
    frame = all;
    shown = plants;
}
