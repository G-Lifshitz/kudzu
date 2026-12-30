#pragma once
#include "Ages.h"
#include "Desktop.h"
#include "Sheet.h"
#include <chrono>
#include <mutex>
#include <thread>

/// Looks at the desktop and draws plants on a thread of its own, so that a slow answer from Explorer
/// never holds up our windows, and our drawing never holds up Explorer.
class Garden {
public:
    struct Scene {
        std::vector<PlantPicture> plants;
        HWND host = nullptr, list = nullptr;
    };

    /// Sends `message` to `owner` whenever `take` has something new, or with a 1 if there is no desktop to look at.
    Garden(HWND owner, UINT message);
    ~Garden();
    void look();
    void choose(bool shown, bool pretendOld);
    std::shared_ptr<const Scene> take();

private:
    struct Plant {
        std::shared_ptr<void> art;
        Moment written = 0;
        int days = -1, icon = 0;
        std::shared_ptr<const std::vector<uint8_t>> picture;
        RECT frame{};
        bool pretended = false;
    };
    struct Bloom {
        std::shared_ptr<void> art;
        std::wstring id;
        int days, icon;
        RECT frame;
        std::chrono::steady_clock::time_point start;
    };

    HWND owner;
    UINT message;
    HANDLE wake;
    std::mutex lock;
    bool stopping = false, due = true, shown = true, pretendOld = false;
    std::shared_ptr<const Scene> latest;

    // Only touched by the thread.
    std::map<std::wstring, Plant> plants;
    std::map<std::wstring, Plant> before;
    std::vector<Bloom> blooms;
    Openings openings;
    HWND host = nullptr, list = nullptr;
    bool looked = false;
    std::thread thread;

    void run();
    bool scan(bool shown, bool pretendOld);
    void publish();
};

/// Whether anything may move at all: not on battery saver, nor when Windows is asked to keep still.
bool mayMove();
/// Whether other windows hide this part of the desktop.
bool isCovered(const RECT& part, HWND desktop);
