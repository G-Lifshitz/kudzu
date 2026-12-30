#include "Desktop.h"
#include <shellscalingapi.h>

HWND findDesktopView() {
    // In the shell's own window, or in a window next to it on some versions of Windows.
    if (HWND v = FindWindowExW(GetShellWindow(), nullptr, L"SHELLDLL_DefView", nullptr)) return v;
    for (HWND w = nullptr; (w = FindWindowExW(nullptr, w, L"WorkerW", nullptr));) {
        if (HWND v = FindWindowExW(w, nullptr, L"SHELLDLL_DefView", nullptr)) return v;
    }
    return nullptr;
}

static ComPtr<IFolderView2> desktopFolderView() {
    ComPtr<IShellWindows> windows;
    if (FAILED(CoCreateInstance(CLSID_ShellWindows, nullptr, CLSCTX_ALL, IID_PPV_ARGS(&windows)))) return nullptr;
    VARIANT where{}, empty{};
    where.vt = VT_I4;
    where.lVal = CSIDL_DESKTOP;
    long handle = 0;
    ComPtr<IDispatch> desktop;
    if (windows->FindWindowSW(&where, &empty, SWC_DESKTOP, &handle, SWFO_NEEDDISPATCH, &desktop) != S_OK) return nullptr;
    ComPtr<IServiceProvider> provider;
    ComPtr<IShellBrowser> browser;
    ComPtr<IShellView> view;
    ComPtr<IFolderView2> folder;
    if (FAILED(desktop.As(&provider)) || FAILED(provider->QueryService(SID_STopLevelBrowser, IID_PPV_ARGS(&browser)))
        || FAILED(browser->QueryActiveShellView(&view)) || FAILED(view.As(&folder))) return nullptr;
    return folder;
}

std::optional<DesktopView> readDesktop() {
    DesktopView out;
    out.view = findDesktopView();
    auto folder = desktopFolderView();
    if (!out.view || !folder) return std::nullopt;
    out.list = FindWindowExW(out.view, nullptr, L"SysListView32", nullptr);
    out.host = GetParent(out.view);

    DWORD flags = 0;
    folder->GetCurrentFolderFlags(&flags);
    out.hidden = (flags & FWF_NOICONS) || !out.list || !IsWindowVisible(out.list);
    FOLDERVIEWMODE mode;
    int points = 48, count = 0;
    folder->GetViewModeAndIconSize(&mode, &points);
    // The view's own idea of its scale stays as it was when Explorer started; the display's is what it draws by.
    UINT dpi = 96, same;
    GetDpiForMonitor(MonitorFromWindow(out.view, MONITOR_DEFAULTTOPRIMARY), MDT_EFFECTIVE_DPI, &dpi, &same);
    out.iconSize = MulDiv(points, dpi, 96);
    if (noting()) {
        POINT spacing{};
        folder->GetSpacing(&spacing);
        note(L"icon size %d, display %u dpi, view %u dpi, spacing %d,%d", points, dpi, GetDpiForWindow(out.view), spacing.x, spacing.y);
    }
    // What Explorer gives as an icon's position is this far above where it draws it, at any scale.
    constexpr int down = 5;
    if (FAILED(folder->ItemCount(SVGIO_ALLVIEW, &count))) return std::nullopt;
    if (out.hidden) return out;

    for (int i = 0; i < count; i++) {
        PITEMID_CHILD id = nullptr;
        POINT at;
        if (folder->Item(i, &id) != S_OK) continue;
        HRESULT placed = folder->GetItemPosition(id, &at);
        CoTaskMemFree(id);
        ComPtr<IShellItem2> item;
        if (FAILED(placed) || FAILED(folder->GetItem(i, IID_PPV_ARGS(&item)))) continue;
        // The Recycle Bin, This PC and so on have no path, and no age either.
        PWSTR path = nullptr;
        if (FAILED(item->GetDisplayName(SIGDN_FILESYSPATH, &path))) continue;
        Icon icon;
        icon.path = path;
        CoTaskMemFree(path);
        icon.name = PathFindFileNameW(icon.path.c_str());
        ClientToScreen(out.list, &at);
        at.y += down;
        icon.frame = {at.x, at.y, at.x + out.iconSize, at.y + out.iconSize};
        icon.item = item;
        out.icons.push_back(std::move(icon));
    }
    return out;
}

Picture iconPicture(IShellItem2* item, int size) {
    Picture out;
    ComPtr<IShellItemImageFactory> maker;
    if (!item || FAILED(item->QueryInterface(IID_PPV_ARGS(&maker)))) return out;
    HBITMAP bitmap = nullptr;
    // A preview if Explorer has made one already, or else the plain icon.
    int within = size * 78 / 84;
    bool preview = SUCCEEDED(maker->GetImage({within, within}, SIIGBF_RESIZETOFIT | SIIGBF_THUMBNAILONLY | SIIGBF_INCACHEONLY, &bitmap));
    if (!preview && FAILED(maker->GetImage({size, size}, SIIGBF_RESIZETOFIT | SIIGBF_ICONONLY, &bitmap))) return out;
    BITMAP b{};
    GetObjectW(bitmap, sizeof b, &b);
    BITMAPINFO info{};
    info.bmiHeader = {sizeof(BITMAPINFOHEADER), b.bmWidth, -std::abs(b.bmHeight), 1, 32, BI_RGB};
    out.width = b.bmWidth;
    out.height = std::abs(b.bmHeight);
    out.bgra.resize(static_cast<size_t>(out.width) * out.height * 4);
    HDC dc = GetDC(nullptr);
    int rows = GetDIBits(dc, bitmap, 0, out.height, out.bgra.data(), &info, DIB_RGB_COLORS);
    ReleaseDC(nullptr, dc);
    DeleteObject(bitmap);
    if (!rows) return {};
    // Pictures without transparency come with an alpha of zero throughout.
    bool clear = true;
    for (size_t i = 3; i < out.bgra.size() && clear; i += 4) clear = out.bgra[i] == 0;
    if (clear) for (size_t i = 3; i < out.bgra.size(); i += 4) out.bgra[i] = 255;
    if (!preview || out.width <= 0 || out.height <= 0) return out;
    // Explorer draws previews a little smaller than icons, and standing on the bottom. It may hand over a
    // smaller one than asked for, so this makes it the size it's drawn at.
    Picture square{size, size, std::vector<uint8_t>(static_cast<size_t>(size) * size * 4)};
    int longer = std::max(out.width, out.height);
    int w = std::max(1, out.width * within / longer), h = std::max(1, out.height * within / longer);
    int left = (size - w) / 2, top = std::max(0, size - h - size * 4 / 84);
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
        auto from = out.bgra.data() + (static_cast<size_t>(y * out.height / h) * out.width + x * out.width / w) * 4;
        std::copy_n(from, 4, square.bgra.data() + (static_cast<size_t>(y + top) * size + left + x) * 4);
    }
    return square;
}
