#pragma once
#include "../runtime/port_abi.h"

#ifdef __cplusplus
extern "C" {
#endif

enum e_port_keycap_color {
    k_keycap_silver, k_keycap_green, k_keycap_red, k_keycap_blue, k_keycap_gold, k_keycap_color_count
};

// A private-use character encodes both the resolved binding and its action color.
enum { k_keycap_first = 0xe800, k_keycap_stride = 128 };
PORT_MS_ABI unsigned port_keycap_character(const char *label, enum e_port_keycap_color color);
// Native s_font_cache_character_metrics immediately followed by packed ARGB4444 pixels.
PORT_MS_ABI const void *port_keycap_record(unsigned character, int line_height);

#ifdef __cplusplus
}
#endif
