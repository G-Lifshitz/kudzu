#include "Garden.h"
#include "Art.h"
#include <dwmapi.h>

using Clock = std::chrono::steady_clock;
static double since(Clock::time_point t) { return std::chrono::duration<double>(Clock::now() - t).count(); }

/// Slow enough to be cheap, and Windows redraws only when a new picture comes.
constexpr int framesPerSecond = 15;
constexpr int freshBefore = 7;

bool mayMove() {
    SYSTEM_POWER_STATUS power;
    if (GetSystemPowerStatus(&power) && power.SystemStatusFlag) return false;
    BOOL animate = TRUE;
    SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animate, 0);
    return animate;
}

bool isCovered(const RECT& part, HWND desktop) {
    struct Search { RECT part; HWND desktop; bool found; } search{part, desktop, false};
    EnumWindows([](HWND w, LPARAM p) -> BOOL {
        auto& s = *reinterpret_cast<Search*>(p);
        if (w == s.desktop) return FALSE;   // everything after this is behind the desktop
        if (!IsWindowVisible(w) || IsIconic(w) || (GetWindowLongW(w, GWL_EXSTYLE) & (WS_EX_LAYERED | WS_EX_TRANSPARENT))) return TRUE;
        DWORD cloaked = 0;
        DwmGetWindowAttribute(w, DWMWA_CLOAKED, &cloaked, sizeof cloaked);
        RECT r, both;
        if (cloaked || FAILED(DwmGetWindowAttribute(w, DWMWA_EXTENDED_FRAME_BOUNDS, &r, sizeof r))) return TRUE;
        s.found = IntersectRect(&both, &r, &s.part) && EqualRect(&both, &s.part);
        return !s.found;
    }, reinterpret_cast<LPARAM>(&search));
    return search.found;
}

Garden::Garden(HWND owner, UINT message) : owner(owner), message(message), wake(CreateEventW(nullptr, FALSE, TRUE, nullptr)) {
    thread = std::thread([this] { run(); });
}

Garden::~Garden() {
    { std::lock_guard hold(lock); stopping = true; }
    SetEvent(wake);
    thread.join();
    CloseHandle(wake);
}

void Garden::look() {
    { std::lock_guard hold(lock); due = true; }
    SetEvent(wake);
}

void Garden::choose(bool show, bool old) {
    { std::lock_guard hold(lock); shown = show; pretendOld = old; due = true; }
    SetEvent(wake);
}

std::shared_ptr<const Garden::Scene> Garden::take() {
    std::lock_guard hold(lock);
    return std::move(latest);
}

void Garden::run() {
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_BELOW_NORMAL);
    for (;;) {
        DWORD index;
        CoWaitForMultipleHandles(COWAIT_DISPATCH_CALLS | COWAIT_DISPATCH_WINDOW_MESSAGES, blooms.empty() ? INFINITE : 1000 / framesPerSecond, 1, &wake, &index);
        bool show, old, scanNow;
        {
            std::lock_guard hold(lock);
            if (stopping) break;
            show = shown; old = pretendOld; scanNow = due; due = false;
        }
        bool changed = scanNow && scan(show, old);
        if (changed || !blooms.empty()) publish();
    }
    plants.clear();
    before.clear();
    blooms.clear();
    CoUninitialize();
}

bool Garden::scan(bool show, bool old) {
    auto start = Clock::now();
    if (!show) {
        // Whatever is dealt with meanwhile isn't noticed, as on the Mac.
        before.clear(); blooms.clear(); looked = false;
        return true;
    }
    auto desktop = readDesktop();
    if (!desktop) { note(L"no desktop"); PostMessageW(owner, message, 1, 0); return false; }
    double asked = since(start);
    host = desktop->host; list = desktop->list;
    openings.refresh();

    Moment now = rightNow();
    int drawn = 0;
    std::map<std::wstring, Plant> seen;
    for (auto& icon : desktop->icons) {
        auto dates = fileDates(icon.path);
        if (!dates) continue;
        auto seed = seedFor(icon.name);
        int days = old ? pretendDays(seed) : daysIgnored(lastTouched(*dates, openings.opened(icon.path)), now);
        Plant p;
        if (auto it = plants.find(icon.path); it != plants.end()) p = it->second;
        // The shape is looked at again only when the file changes, since that takes the longest.
        if (days >= freshBefore && (!p.art || p.written != dates->written)) {
            auto picture = iconPicture(icon.item.Get(), 128);
            p.art = {kudzu_plant(seed, picture.bgra.data(), picture.width, picture.height), kudzu_free};
            p.picture = nullptr;
        }
        if (days < freshBefore) p.picture = nullptr;
        else if (!p.picture || p.days != days || p.icon != desktop->iconSize) {
            int side = kudzu_side(desktop->iconSize);
            auto pixels = std::make_shared<std::vector<uint8_t>>(static_cast<size_t>(side) * side * 4);
            kudzu_draw(p.art.get(), days, desktop->iconSize, -1, pixels->data());
            p.picture = pixels;
            drawn++;
        }
        p.written = dates->written; p.days = days; p.icon = desktop->iconSize; p.frame = icon.frame; p.pretended = old;
        if (noting()) note(L"icon %d,%d %dpx %d days (created %d written %d changed %d accessed %d opened %d) %s", icon.frame.left, icon.frame.top, desktop->iconSize, days,
                           daysIgnored(dates->created, now), daysIgnored(dates->written, now), daysIgnored(dates->changed, now), daysIgnored(dates->accessed, now),
                           daysIgnored(openings.opened(icon.path), now), icon.name.c_str());
        seen[icon.path] = std::move(p);
    }

    if (looked && !desktop->hidden && mayMove()) {
        for (auto& [path, was] : before) {
            if (was.days < freshBefore || was.pretended) continue;
            auto it = seen.find(path);
            if (it != seen.end() && it->second.days >= freshBefore) continue;
            bool covered = isCovered(was.frame, GetAncestor(host, GA_ROOT));
            note(L"%s %s", covered ? L"covered, so no bloom for" : L"bloom for", path.c_str());
            if (covered) continue;
            blooms.push_back({was.art, L"bloom " + path, was.days, was.icon, was.frame, Clock::now()});
        }
    }
    looked = !desktop->hidden;
    before = seen;
    plants = std::move(seen);
    note(L"looked: %zu icons, %d drawn, hidden %d, asking %.1f ms, all %.1f ms", desktop->icons.size(), drawn, desktop->hidden, asked * 1000, since(start) * 1000);
    if (desktop->hidden) before.clear();
    return true;
}

void Garden::publish() {
    auto scene = std::make_shared<Scene>();
    scene->host = host; scene->list = list;
    bool show;
    { std::lock_guard hold(lock); show = shown; }
    auto add = [&](const std::wstring& id, const RECT& icon, int size, std::shared_ptr<const std::vector<uint8_t>> picture) {
        int pad = static_cast<int>(std::lround(kudzu_padding(size)));
        scene->plants.push_back({id, {icon.left - pad, icon.top - pad}, kudzu_side(size), std::move(picture)});
    };
    if (show) for (auto& [path, p] : before) if (p.picture) add(path, p.frame, p.icon, p.picture);
    std::erase_if(blooms, [](auto& b) { return since(b.start) >= kudzu_bloom_seconds(); });
    for (auto& b : blooms) {
        int side = kudzu_side(b.icon);
        auto pixels = std::make_shared<std::vector<uint8_t>>(static_cast<size_t>(side) * side * 4);
        kudzu_draw(b.art.get(), b.days, b.icon, since(b.start) / kudzu_bloom_seconds(), pixels->data());
        add(b.id, b.frame, b.icon, pixels);
    }
    { std::lock_guard hold(lock); latest = scene; }
    PostMessageW(owner, message, 0, 0);
}
