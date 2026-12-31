#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Keep in step with core/src/lib.rs. -1 means "not in this packet".
typedef struct {
    float stroke_rate;
    int32_t strokes;
    int32_t distance_m;
    int32_t pace_s;
    int32_t power_w;
    int32_t resistance;
    int32_t kcal;
    int32_t heart_rate;
    int32_t elapsed_s;
} RowerSample;

bool rower_parse(const uint8_t *data, size_t len, RowerSample *out);
