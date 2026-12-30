#pragma once
#include "Common.h"

struct Icon {
    /// Full path, wherever the desktop really is: OneDrive and the public desktop included.
    std::wstring path, name;
    /// The square the icon is drawn in, in screen pixels.
    RECT frame;
    ComPtr<IShellItem2> item;
};

struct DesktopView {
    /// Explorer's windows: the one with the icons in it, and what that is in.
    HWND view = nullptr, list = nullptr, host = nullptr;
    int iconSize = 0;
    bool hidden = false;
    std::vector<Icon> icons;
};

/// Asks Explorer what's on the desktop and where. Nothing is moved or changed.
/// Nothing if Explorer isn't there, which must not look like an empty desktop.
std::optional<DesktopView> readDesktop();
HWND findDesktopView();

struct Picture {
    int width = 0, height = 0;
    std::vector<uint8_t> bgra;   // rows from the top, colours multiplied by alpha
};
/// What Explorer shows for a file, as long as that takes no opening or downloading it.
Picture iconPicture(IShellItem2* item, int size);
