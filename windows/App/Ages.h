#pragma once
#include "Common.h"

/// When something happened, in the 100-nanosecond steps files use. 0 is never.
using Moment = uint64_t;
constexpr Moment oneDay = 864000000000ull;

struct FileDates {
    Moment created = 0, written = 0, changed = 0, accessed = 0;
};
/// Asks for the dates alone, which leaves the file unopened as far as Windows is concerned.
std::optional<FileDates> fileDates(const std::wstring& path);

/// The most recent sign that someone cared about a file. See windows/README.md for why each is or isn't here.
Moment lastTouched(const FileDates& dates, Moment opened);
int daysIgnored(Moment touched, Moment now);
Moment rightNow();

/// What Windows itself remembers having opened from the desktop and folders. Only ever read.
class Openings {
public:
    void refresh();
    Moment opened(const std::wstring& path) const;
private:
    /// Shortcuts and programs by full path, in lower case.
    std::map<std::wstring, Moment> started;
    struct Link { Moment written; std::wstring target; };
    /// Explorer's own shortcuts to the documents it opened, by file name.
    std::map<std::wstring, Link> links;
    std::map<std::wstring, Moment> documents;
};

std::wstring rot13(std::wstring s);
std::wstring lower(std::wstring s);
/// The age every file is given by All Files Old, as on the Mac.
int pretendDays(uint32_t seed);
/// The number a file's plant grows from.
uint32_t seedFor(const std::wstring& name);
