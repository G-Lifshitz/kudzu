#pragma once
#include <cstdint>

// The art is Swift, shared with the Mac app. See Art/Bridge.swift.
extern "C" {
uint32_t kudzu_seed(const uint8_t* name, int32_t count);
void* kudzu_plant(uint32_t seed, const uint8_t* bgra, int32_t width, int32_t height);
void kudzu_free(void* plant);
int32_t kudzu_side(double icon);
double kudzu_padding(double icon);
double kudzu_bloom_seconds();
bool kudzu_draw(void* plant, int32_t days, double icon, double bloom, uint8_t* bgra);
void kudzu_leaf(int32_t side, uint8_t* bgra);
}
