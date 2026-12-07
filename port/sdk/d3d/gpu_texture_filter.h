// Immutable sampled textures whose native format cannot be linearly filtered.
// The converter's output is tightly packed in host byte order across all levels.
#pragma once
#include "gpu_crt.h"
#include "../../data/texture_convert.h"

namespace gpu_texture
{
inline uint16_t half_bits(uint32_t bits)
{
    const unsigned sign = (bits >> 16) & 0x8000;
    unsigned exponent = (bits >> 23) & 255, mantissa = bits & 0x7fffff;
    if (exponent == 255) return sign | (mantissa ? 0x7e00 : 0x7c00);
    if (exponent > 142) return sign | 0x7c00;
    if (exponent < 102) return sign;
    // A half subnormal has an implicit zero. Include the float's hidden bit
    // before shifting and round to nearest even, including across exponents.
    unsigned shift = exponent < 113 ? 126 - exponent : 13;
    if (exponent < 113) mantissa |= 0x800000;
    unsigned result = (exponent < 113 ? 0 : (exponent - 112) << 10) + (mantissa >> shift);
    unsigned remainder = mantissa & ((1u << shift) - 1), midpoint = 1u << (shift - 1);
    return sign | (result + (remainder > midpoint || (remainder == midpoint && (result & 1))));
}

inline void convert_to_half(void *data, s_pc_texture_info &info)
{
    const bool wide = info.pc_format == k_pc_format_r32_sfloat || info.pc_format == k_pc_format_r32g32_sfloat ||
                      info.pc_format == k_pc_format_r32g32b32a32_sfloat;
    const bool snorm = info.pc_format == k_pc_format_r16_snorm || info.pc_format == k_pc_format_r16g16_snorm ||
                       info.pc_format == k_pc_format_r16g16b16a16_snorm;
    auto *bytes = static_cast<uint8_t *>(data);
    for (unsigned i = 0; i < info.total_size / (wide ? 4 : 2); ++i) {
        uint32_t bits;
        if (wide) {
            memcpy(&bits, bytes + i * 4, sizeof(bits));
        } else {
            uint16_t code;
            memcpy(&code, bytes + i * 2, sizeof(code));
            float value = snorm ? (int16_t(code) == -32768 ? -1.0f : int16_t(code) / 32767.0f) : code / 65535.0f;
            memcpy(&bits, &value, sizeof(bits));
        }
        uint16_t half = half_bits(bits);
        memcpy(bytes + i * 2, &half, sizeof(half));
    }
    if (wide) {
        info.bytes_per_block /= 2;
        info.total_size /= 2;
        for (unsigned i = 0; i < info.levels; ++i) {
            auto &level = info.level[i];
            level.offset /= 2;
            level.row_pitch /= 2;
            level.slice_pitch /= 2;
            level.layer_pitch /= 2;
        }
    }
    info.pc_format = info.bytes_per_block == 2   ? k_pc_format_r16_sfloat
                     : info.bytes_per_block == 4 ? k_pc_format_r16g16_sfloat
                                                 : k_pc_format_r16g16b16a16_sfloat;
}
} // namespace gpu_texture
