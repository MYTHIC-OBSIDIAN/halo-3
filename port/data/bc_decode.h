// BC4 is also the alpha block of BC3 and each of the two channels of BC5.
// The caller has already converted Xenos tiled, big-endian storage to PC block order.
#pragma once
#include <stdint.h>

namespace bc
{
// A constant divisor lets mobile compilers interpolate both palettes without integer division.
template <int Divisor> inline void interpolate(int a, int b, int *palette)
{
    for (int i = 1; i < Divisor; ++i) {
        const int sum = (Divisor - i) * a + i * b;
        palette[i + 1] = (sum + (sum < 0 ? -Divisor / 2 : Divisor / 2)) / Divisor;
    }
}

template <bool Signed = false> inline void decode_channel(const uint8_t *block, uint8_t *texels, uint32_t stride)
{
    int a = Signed ? (int8_t)block[0] : block[0];
    int b = Signed ? (int8_t)block[1] : block[1];
    if (a == -128) a = -127;
    if (b == -128) b = -127;
    int palette[8] = {a, b, 0, 0, 0, 0, Signed ? -127 : 0, Signed ? 127 : 255};
    if (a > b)
        interpolate<7>(a, b, palette);
    else
        interpolate<5>(a, b, palette);
    for (int half = 0; half < 2; ++half) {
        const uint8_t *p = block + 2 + 3 * half;
        uint32_t codes = p[0] | (p[1] << 8) | (p[2] << 16);
        for (int i = 0; i < 8; ++i, codes >>= 3) texels[(8 * half + i) * stride] = (uint8_t)palette[codes & 7];
    }
}
} // namespace bc
