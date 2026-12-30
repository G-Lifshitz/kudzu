#include "../App/Ages.h"
#include "../App/Art.h"
#include "Reference.h"
#include <cstdio>
#include <cstdlib>

static int failures;
#define CHECK(what) do { if (!(what)) { failures++; printf("FAILED line %d: %s\n", __LINE__, #what); } } while (0)

bool noting() { return false; }
void note(const wchar_t*, ...) {}

using Pixels = std::vector<uint8_t>;
static Pixels drawn(void* plant, int days, double icon = 64, double bloom = -1) {
    int side = kudzu_side(icon);
    Pixels p(static_cast<size_t>(side) * side * 4);
    kudzu_draw(plant, days, icon, bloom, p.data());
    return p;
}
static size_t covered(const Pixels& p) {
    size_t n = 0;
    for (size_t i = 3; i < p.size(); i += 4) n += p[i] > 0;
    return n;
}

static void ages() {
    Moment now = 1000 * oneDay;
    CHECK(daysIgnored(now - 7 * oneDay, now) == 7);
    CHECK(daysIgnored(now - 7 * oneDay + 1, now) == 6);
    CHECK(daysIgnored(now + oneDay, now) == 0);
    CHECK(daysIgnored(0, now) == 0);
    FileDates d{100, 300, 200, 900};
    CHECK(lastTouched(d, 0) == 300);
    CHECK(lastTouched(d, 400) == 400);
    CHECK(rot13(L"Hello, {F4E57C4B}.lnk") == L"Uryyb, {S4R57P4O}.yax");
    CHECK(rot13(rot13(L"C:\\Users\\Name")) == L"C:\\Users\\Name");
    CHECK(lower(L"ÀB.TXT") == L"àb.txt");
    CHECK(!fileDates(L"C:\\no such file"));
    // The same numbers as stableHash on the Mac.
    CHECK(seedFor(L"") == 5381);
    CHECK(seedFor(L"a") == 177670);
    CHECK(seedFor(L"é") == 5866513);
    for (uint32_t i = 0; i < 4; i++) CHECK(pretendDays(i) >= 7);
}

static void art() {
    void* a = kudzu_plant(5, nullptr, 0, 0);
    void* b = kudzu_plant(6, nullptr, 0, 0);
    CHECK(kudzu_side(64) == 160);
    CHECK(kudzu_side(48) == 120);
    CHECK(covered(drawn(a, 0)) == 0);
    CHECK(covered(drawn(a, 6)) == 0);
    auto dust = drawn(a, 14), moss = drawn(a, 46), jungle = drawn(a, 130);
    CHECK(covered(dust) > 1000);
    CHECK(covered(moss) > covered(dust));
    CHECK(covered(jungle) > covered(moss));
    CHECK(drawn(a, 130) == jungle);
    CHECK(drawn(b, 130) != jungle);
    CHECK(covered(drawn(a, 130, 64, 0.5)) > 1000);
    CHECK(covered(drawn(a, 130, 64, 1)) == 0);
    for (double icon : {16.0, 32.0, 72.0, 96.0, 256.0}) CHECK(covered(drawn(a, 130, icon)) > 0);

    // Plants keep to the outline: a picture that's solid only in its lower half gets no dust above it.
    Pixels half(64 * 64 * 4);
    for (size_t i = half.size() / 2; i < half.size(); i++) half[i] = 255;
    void* low = kudzu_plant(5, half.data(), 64, 64);
    auto p = drawn(low, 14);
    auto alpha = [&](int x, int y) { return p[(static_cast<size_t>(y + 48) * 160 + x + 48) * 4 + 3]; };
    CHECK(alpha(32, 16) == 0);
    CHECK(alpha(32, 48) > 0);
    // Colours are multiplied by alpha, or Windows would draw bright edges.
    for (size_t i = 0; i < jungle.size(); i += 4) if (std::max({jungle[i], jungle[i + 1], jungle[i + 2]}) > jungle[i + 3] + 1) { CHECK(!"multiplied"); break; }
    kudzu_free(a); kudzu_free(b); kudzu_free(low);
}

/// The same plants as the Mac draws, within what differs between two ways of smoothing edges.
static void sameAsTheMac() {
    for (auto& r : references) {
        void* plant = kudzu_plant(r.seed, nullptr, 0, 0);
        auto p = drawn(plant, r.days);
        kudzu_free(plant);
        int worst = 0, total = 0;
        for (int cell = 0; cell < 400; cell++) for (int c = 0; c < 4; c++) {
            int sum = 0;
            for (int y = 0; y < 8; y++) for (int x = 0; x < 8; x++) sum += p[((cell / 20 * 8 + y) * 160 + cell % 20 * 8 + x) * 4 + (c == 3 ? 3 : 2 - c)];
            char hex[3] = {r.grid[(cell * 4 + c) * 2], r.grid[(cell * 4 + c) * 2 + 1], 0};
            int off = std::abs(sum / 64 - static_cast<int>(strtol(hex, nullptr, 16)));
            worst = std::max(worst, off);
            total += off;
        }
        printf("plant %u at %d days: %.2f of 255 from the Mac's on average, at most %d\n", r.seed, r.days, total / 1600.0, worst);
        // The fuzz on moss is half a pixel thin, so one spot full of it can be a few percent off.
        CHECK(worst <= 12);
        CHECK(total < 1600);
    }
}

int main() {
    setvbuf(stdout, nullptr, _IONBF, 0);   // so that a crash doesn't take the last lines with it
    ages();
    puts("ages done");
    art();
    puts("art done");
    sameAsTheMac();
    printf(failures ? "%d failed\n" : "all passed\n", failures);
    return failures != 0;
}
