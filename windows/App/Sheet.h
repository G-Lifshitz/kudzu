#pragma once
#include "Common.h"

/// A finished picture of one plant.
struct PlantPicture {
    std::wstring id;
    /// Top left corner, in screen pixels.
    POINT at;
    int side;
    std::shared_ptr<const std::vector<uint8_t>> bgra;
    bool operator==(const PlantPicture& o) const { return id == o.id && at.x == o.at.x && at.y == o.at.y && side == o.side && bgra == o.bgra; }
    RECT frame() const { return {at.x, at.y, at.x + side, at.y + side}; }
};

/// Where in the pile of windows the plants go.
enum class Layer { child, owned, bottom };

/// The see-through window with the plants of one display. It is only as big as the plants need, Windows keeps
/// the finished picture, and nothing runs while they stay as they are.
class Sheet {
public:
    ~Sheet();
    /// Changes only what's different from before.
    void show(const std::vector<PlantPicture>& plants, HWND host, Layer layer);
    /// Whether Explorer is still showing the window.
    bool lost(HWND host) const { return window && (!IsWindow(window) || host != this->host); }
    HWND handle() const { return window; }
    static void prepare();
private:
    HWND window = nullptr, host = nullptr;
    RECT frame{};
    std::vector<PlantPicture> shown;
    bool make(HWND host, Layer layer);
};
