#include "Ages.h"
#include "Art.h"

static Moment moment(LARGE_INTEGER t) { return t.QuadPart > 0 ? static_cast<Moment>(t.QuadPart) : 0; }
static Moment moment(FILETIME t) { return static_cast<Moment>(t.dwHighDateTime) << 32 | t.dwLowDateTime; }

Moment rightNow() {
    FILETIME t;
    GetSystemTimeAsFileTime(&t);
    return moment(t);
}

std::optional<FileDates> fileDates(const std::wstring& path) {
    HANDLE file = CreateFileW(path.c_str(), FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                              OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_OPEN_NO_RECALL, nullptr);
    if (file == INVALID_HANDLE_VALUE) return std::nullopt;
    FILE_BASIC_INFO info{};
    BOOL ok = GetFileInformationByHandleEx(file, FileBasicInfo, &info, sizeof info);
    CloseHandle(file);
    if (!ok) return std::nullopt;
    return FileDates{moment(info.CreationTime), moment(info.LastWriteTime), moment(info.ChangeTime), moment(info.LastAccessTime)};
}

Moment lastTouched(const FileDates& d, Moment opened) { return std::max({d.created, d.written, d.changed, opened}); }

int daysIgnored(Moment touched, Moment now) { return touched == 0 || touched >= now ? 0 : static_cast<int>((now - touched) / oneDay); }

int pretendDays(uint32_t seed) {
    static const int days[] = {14, 46, 100, 130};
    return days[seed % 4];
}

uint32_t seedFor(const std::wstring& name) {
    int n = WideCharToMultiByte(CP_UTF8, 0, name.c_str(), static_cast<int>(name.size()), nullptr, 0, nullptr, nullptr);
    std::string s(n, 0);
    WideCharToMultiByte(CP_UTF8, 0, name.c_str(), static_cast<int>(name.size()), s.data(), n, nullptr, nullptr);
    return kudzu_seed(reinterpret_cast<const uint8_t*>(s.data()), n);
}

std::wstring rot13(std::wstring s) {
    for (auto& c : s) {
        if (c >= L'a' && c <= L'z') c = L'a' + (c - L'a' + 13) % 26;
        else if (c >= L'A' && c <= L'Z') c = L'A' + (c - L'A' + 13) % 26;
    }
    return s;
}

std::wstring lower(std::wstring s) {
    if (!s.empty()) CharLowerBuffW(s.data(), static_cast<DWORD>(s.size()));
    return s;
}

void Openings::refresh() {
    PWSTR folder = nullptr;
    if (recent.empty() && SUCCEEDED(SHGetKnownFolderPath(FOLDERID_Recent, KF_FLAG_DONT_VERIFY, nullptr, &folder))) recent = folder;
    CoTaskMemFree(folder);

    // Explorer counts what is started through it here: shortcuts in one list, programs in the other.
    started.clear();
    for (auto list : {L"{F4E57C4B-2036-45F0-A9AB-443BCFE33D9F}", L"{CEBFF5CD-ACE2-4F4F-9178-9926F41749EA}"}) {
        auto path = std::wstring(L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\UserAssist\\") + list + L"\\Count";
        HKEY key;
        if (RegOpenKeyExW(HKEY_CURRENT_USER, path.c_str(), 0, KEY_QUERY_VALUE, &key) != ERROR_SUCCESS) continue;
        for (DWORD i = 0;; i++) {
            wchar_t name[2048];
            BYTE data[128];
            DWORD chars = ARRAYSIZE(name), bytes = sizeof data, type;
            LSTATUS s = RegEnumValueW(key, i, name, &chars, nullptr, &type, data, &bytes);
            if (s == ERROR_MORE_DATA) continue;
            if (s != ERROR_SUCCESS) break;
            if (type != REG_BINARY || bytes < 68) continue;
            FILETIME last;
            memcpy(&last, data + 60, sizeof last);
            auto what = rot13({name, chars});
            // Well-known folders are written as {guid}\rest.
            GUID id;
            auto end = what.find(L'}');
            if (what.starts_with(L"{") && end != std::wstring::npos && SUCCEEDED(CLSIDFromString(what.substr(0, end + 1).c_str(), &id))) {
                PWSTR base = nullptr;
                if (SUCCEEDED(SHGetKnownFolderPath(id, KF_FLAG_DONT_VERIFY, nullptr, &base))) what = base + what.substr(end + 1);
                CoTaskMemFree(base);
            }
            auto& known = started[lower(what)];
            known = std::max(known, moment(last));
        }
        RegCloseKey(key);
    }
}

Moment Openings::opened(const std::wstring& path) const {
    Moment last = 0;
    if (auto it = started.find(lower(path)); it != started.end()) last = it->second;
    // Explorer keeps a shortcut to each document it opened, named after it. Its age is all that's looked at.
    if (!recent.empty()) {
        WIN32_FILE_ATTRIBUTE_DATA link;
        auto shortcut = recent + L"\\" + PathFindFileNameW(path.c_str()) + L".lnk";
        if (GetFileAttributesExW(shortcut.c_str(), GetFileExInfoStandard, &link)) last = std::max(last, moment(link.ftLastWriteTime));
    }
    return last;
}
