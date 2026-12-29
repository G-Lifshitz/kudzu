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

/// The see-through window with the plants of one display. It is only as big as the plants need, Windows keeps
/// the finished picture, and nothing runs while they stay as they are.
///
/// It belongs to Explorer's desktop window, which keeps it right above the icons whatever the desktop does.
/// That also ties our thread's input to Explorer's, so this thread must never keep anyone waiting.
class Sheet {
public:
    ~Sheet();
    /// Changes only what's different from before.
    void show(const std::vector<PlantPicture>& plants, HWND host);
    static void prepare();
private:
    HWND window = nullptr, host = nullptr;
    RECT frame{};
    std::vector<PlantPicture> shown;
    bool make(HWND host);
};
