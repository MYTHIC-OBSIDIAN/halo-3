#pragma once

enum { PORT_RESOLUTION_TIERS = 6, PORT_RESOLUTION_CHOICES = 2 * PORT_RESOLUTION_TIERS + 4 }; // + Display

// Custom render targets are halved by MSAA and split-screen, and must fit
// the game's address space. Use the same limits for the INI and the menu.
static inline int port_resolution_supported(unsigned long w, unsigned long h)
{
    return w >= 640 && w <= 7680 && h >= 360 && h <= 4320 &&
           !(w & 1) && !(h & 1) && w * h <= 5120ul * 2160;
}

static inline unsigned port_resolution_tier_width(unsigned w, unsigned h, unsigned tier)
{
    if (!w || !h) { w = 16; h = 9; }
    unsigned long long pairs = ((unsigned long long)tier * w + h) / (2ull * h);
    return pairs <= 3840 ? (unsigned)pairs * 2 : 0;
}
