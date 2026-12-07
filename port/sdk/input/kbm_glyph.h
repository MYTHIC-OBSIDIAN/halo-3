// Retail UI button glyphs. Stick motion (0xe110/0xe111) is separate from a thumb click.
#pragma once

#include "port_input.h"
#include "keycap.h"
#include "interface/user_interface_text_character_types.h"

static inline unsigned port_kbm_glyph_control(long glyph)
{
    static const unsigned controls[] = {
        PORT_XINPUT_A, PORT_XINPUT_B, PORT_XINPUT_X, PORT_XINPUT_Y,
        PORT_XINPUT_LEFT_SHOULDER, PORT_XINPUT_RIGHT_SHOULDER, k_kbm_lt, k_kbm_rt,
        PORT_XINPUT_DPAD_UP, PORT_XINPUT_DPAD_DOWN, PORT_XINPUT_DPAD_LEFT, PORT_XINPUT_DPAD_RIGHT,
        PORT_XINPUT_START, PORT_XINPUT_BACK, PORT_XINPUT_LEFT_THUMB, PORT_XINPUT_RIGHT_THUMB
    };
    if (glyph >= _ui_character_a_button && glyph <= _ui_character_right_thumb)
        return controls[glyph - _ui_character_a_button];
    if (glyph >= _unicode_private_font_icon_animating_left_thumbstick0 &&
        glyph <= _unicode_private_font_icon_animating_left_thumbstick2)
        return PORT_XINPUT_LEFT_THUMB;
    if (glyph >= _unicode_private_font_icon_animating_right_thumbstick0 &&
        glyph <= _unicode_private_font_icon_animating_right_thumbstick2)
        return PORT_XINPUT_RIGHT_THUMB;
    return 0;
}

static inline e_port_keycap_color port_kbm_control_color(unsigned control)
{
    switch (control) {
    case PORT_XINPUT_A: return k_keycap_green;
    case PORT_XINPUT_B: return k_keycap_red;
    case PORT_XINPUT_X: return k_keycap_blue;
    case PORT_XINPUT_Y: return k_keycap_gold;
    default: return k_keycap_silver;
    }
}
