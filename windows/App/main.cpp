#include "Art.h"
#include "Garden.h"
#include <cstdarg>
#include <cstdio>
#include <share.h>

static FILE* notes;
static CRITICAL_SECTION notesLock;
bool noting() { return notes; }
void note(const wchar_t* format, ...) {
    if (!notes) return;
    EnterCriticalSection(&notesLock);
    va_list args;
    va_start(args, format);
    fwprintf(notes, L"%llu ", GetTickCount64());
    vfwprintf(notes, format, args);
    fputwc(L'\n', notes);
    fflush(notes);
    va_end(args);
    LeaveCriticalSection(&notesLock);
}

enum : UINT { trayMessage = WM_APP + 1, sceneMessage, shellMessage };
enum : UINT { showItem = 1, oldItem, quitItem };
enum : UINT_PTR { soonTimer = 1, slowTimer, retryTimer };

static HWND mainWindow;
static Garden* garden;
static std::map<HMONITOR, Sheet> sheets;
static Layer layer = Layer::child;
static bool shown = true, pretendOld = false;
static HWND host, list;
static HWINEVENTHOOK hook;
static ULONG shellNotes;
static UINT taskbarCreated;
static HICON leafIcon;

/// Several things usually change at once, so wait for them to settle.
static void lookSoon(UINT ms = 250) { SetTimer(mainWindow, soonTimer, ms, nullptr); }

static HICON makeLeaf(int side) {
    BITMAPINFO info{};
    info.bmiHeader = {sizeof(BITMAPINFOHEADER), side, -side, 1, 32, BI_RGB};
    void* bits;
    HBITMAP color = CreateDIBSection(nullptr, &info, DIB_RGB_COLORS, &bits, nullptr, 0), mask = CreateBitmap(side, side, 1, 1, nullptr);
    kudzu_leaf(side, static_cast<uint8_t*>(bits));
    ICONINFO icon{TRUE, 0, 0, mask, color};
    HICON made = CreateIconIndirect(&icon);
    DeleteObject(color);
    DeleteObject(mask);
    return made;
}

static void tray(DWORD what) {
    NOTIFYICONDATAW n{sizeof n};
    n.hWnd = mainWindow;
    n.uID = 1;
    n.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP | NIF_SHOWTIP;
    n.uCallbackMessage = trayMessage;
    n.hIcon = leafIcon;
    n.uVersion = NOTIFYICON_VERSION_4;
    wcscpy_s(n.szTip, L"Kudzu");
    BOOL ok = Shell_NotifyIconW(what, &n);
    if (what == NIM_ADD) { Shell_NotifyIconW(NIM_SETVERSION, &n); note(L"tray icon: %d", ok); }
}

static void menu(POINT at) {
    HMENU m = CreatePopupMenu();
    AppendMenuW(m, MF_STRING, showItem, shown ? L"Hide Plants" : L"Show Plants");
    AppendMenuW(m, MF_STRING | (pretendOld ? MF_CHECKED : 0), oldItem, L"All Files Old");
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(m, MF_STRING, quitItem, L"Quit Kudzu");
    SetForegroundWindow(mainWindow);   // or it won't close when something else is clicked
    TrackPopupMenuEx(m, TPM_RIGHTBUTTON, at.x, at.y, mainWindow, nullptr);
    DestroyMenu(m);
}

/// Explorer says when icons are moved, shown or hidden, without anything of ours running inside it.
static void CALLBACK explorerEvent(HWINEVENTHOOK, DWORD event, HWND window, LONG object, LONG child, DWORD, DWORD) {
    // Only what can move, add or hide an icon. Merely asking Explorer about its icons makes it report other
    // things, and answering those with another look would never end.
    switch (event) {
    case EVENT_SYSTEM_CAPTUREEND: case EVENT_SYSTEM_DRAGDROPEND: break;
    case EVENT_OBJECT_SHOW: case EVENT_OBJECT_HIDE: case EVENT_OBJECT_REORDER: case EVENT_OBJECT_LOCATIONCHANGE:
        if (window == list && (object == OBJID_WINDOW || object == OBJID_CLIENT)) break;
        return;
    default: return;
    }
    note(L"event %04X object %d child %d", event, object, child);
    lookSoon();
}

static void watch(HWND newList) {
    if (newList == list && hook) return;
    if (hook) UnhookWinEvent(hook);
    list = newList;
    DWORD process, thread = GetWindowThreadProcessId(list, &process);
    hook = thread ? SetWinEventHook(EVENT_MIN, EVENT_OBJECT_LOCATIONCHANGE, nullptr, explorerEvent, process, thread, WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS) : nullptr;
}

static void watchFiles() {
    if (shellNotes) SHChangeNotifyDeregister(shellNotes);
    PIDLIST_ABSOLUTE desktop = nullptr;
    if (FAILED(SHGetSpecialFolderLocation(nullptr, CSIDL_DESKTOP, &desktop))) return;
    SHChangeNotifyEntry entry{desktop, FALSE};
    shellNotes = SHChangeNotifyRegister(mainWindow, SHCNRF_ShellLevel | SHCNRF_InterruptLevel | SHCNRF_NewDelivery,
                                        SHCNE_CREATE | SHCNE_DELETE | SHCNE_MKDIR | SHCNE_RMDIR | SHCNE_RENAMEITEM | SHCNE_RENAMEFOLDER | SHCNE_UPDATEITEM | SHCNE_UPDATEDIR | SHCNE_ASSOCCHANGED,
                                        shellMessage, 1, &entry);
    CoTaskMemFree(desktop);
}

static void apply() {
    auto scene = garden->take();
    if (!scene) return;
    host = scene->host;
    watch(scene->list);
    std::map<HMONITOR, std::vector<PlantPicture>> by;
    for (auto& p : scene->plants) { RECT f = p.frame(); by[MonitorFromRect(&f, MONITOR_DEFAULTTONEAREST)].push_back(p); }
    for (auto it = sheets.begin(); it != sheets.end();) it = by.contains(it->first) ? std::next(it) : sheets.erase(it);
    if (host) for (auto& [monitor, plants] : by) sheets[monitor].show(plants, host, layer);
}

static LRESULT CALLBACK handle(HWND w, UINT message, WPARAM wp, LPARAM lp) {
    if (message == taskbarCreated && taskbarCreated) {
        // Explorer started again. Our windows went with the old one.
        note(L"taskbar created");
        sheets.clear();
        host = list = nullptr;
        if (hook) { UnhookWinEvent(hook); hook = nullptr; }
        tray(NIM_ADD);
        watchFiles();
        lookSoon(1000);
        SetTimer(w, retryTimer, 2000, nullptr);
        return 0;
    }
    switch (message) {
    case sceneMessage:
        KillTimer(w, retryTimer);
        apply();
        return 0;
    case shellMessage: {
        PIDLIST_ABSOLUTE* items;
        LONG event;
        if (HANDLE lock = SHChangeNotification_Lock(reinterpret_cast<HANDLE>(wp), static_cast<DWORD>(lp), &items, &event)) {
            note(L"shell event %08X", event);
            SHChangeNotification_Unlock(lock);
        }
        lookSoon();
        return 0;
    }
    case trayMessage:
        if (LOWORD(lp) == WM_CONTEXTMENU || LOWORD(lp) == NIN_SELECT || LOWORD(lp) == NIN_KEYSELECT) menu({GET_X_LPARAM(wp), GET_Y_LPARAM(wp)});
        return 0;
    case WM_COMMAND:
        switch (LOWORD(wp)) {
        case showItem: shown = !shown; garden->choose(shown, pretendOld); break;
        case oldItem: pretendOld = !pretendOld; garden->choose(shown, pretendOld); break;
        case quitItem: DestroyWindow(w); break;
        }
        return 0;
    case WM_TIMER:
        if (wp == soonTimer) KillTimer(w, soonTimer);
        garden->look();
        return 0;
    case WM_DISPLAYCHANGE:
    case WM_SETTINGCHANGE:
    case WM_DPICHANGED:
        lookSoon(500);
        return 0;
    case WM_DESTROY:
        tray(NIM_DELETE);
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(w, message, wp, lp);
}

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int) {
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    InitializeCriticalSection(&notesLock);
    int count;
    PWSTR* args = CommandLineToArgvW(GetCommandLineW(), &count);
    for (int i = 1; i < count; i++) {
        std::wstring a = args[i], next = i + 1 < count ? args[i + 1] : L"";
        if (a == L"--log") notes = _wfsopen(next.c_str(), L"w, ccs=UTF-8", _SH_DENYNO);
        if (a == L"--old") pretendOld = true;
        if (a == L"--layer") layer = next == L"owned" ? Layer::owned : next == L"bottom" ? Layer::bottom : Layer::child;
    }
    LocalFree(args);
    CreateMutexW(nullptr, FALSE, L"Local\\KudzuIsRunning");
    if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;

    OleInitialize(nullptr);
    Sheet::prepare();
    WNDCLASSW c{};
    c.lpfnWndProc = handle;
    c.hInstance = instance;
    c.lpszClassName = L"KudzuMain";
    RegisterClassW(&c);
    // Never shown, but a real window: message-only ones aren't told when Explorer or the displays change.
    mainWindow = CreateWindowExW(WS_EX_TOOLWINDOW, c.lpszClassName, L"Kudzu", WS_POPUP, 0, 0, 0, 0, nullptr, nullptr, instance, nullptr);
    taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
    leafIcon = makeLeaf(GetSystemMetrics(SM_CXSMICON));
    tray(NIM_ADD);
    watchFiles();

    {
        Garden own(mainWindow, sceneMessage);
        garden = &own;
        own.choose(shown, pretendOld);
        // For whatever nobody tells us about, and for days going by. Windows may combine it with other work.
        SetCoalescableTimer(mainWindow, slowTimer, 30000, nullptr, 10000);
        MSG m;
        while (GetMessageW(&m, nullptr, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
        sheets.clear();
    }
    if (hook) UnhookWinEvent(hook);
    if (shellNotes) SHChangeNotifyDeregister(shellNotes);
    DestroyIcon(leafIcon);
    OleUninitialize();
    return 0;
}
