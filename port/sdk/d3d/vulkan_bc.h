#pragma once
#include "vulkan_mini.h"
#include "gpu_crt.h"
#include "../../data/bc_decode.h"

namespace vulkan_bc
{
inline VkFormat decoded_format(uint32_t format)
{
    switch (format) {
    case VK_FORMAT_BC1_RGB_UNORM_BLOCK:
    case VK_FORMAT_BC1_RGBA_UNORM_BLOCK:
    case VK_FORMAT_BC2_UNORM_BLOCK:
    case VK_FORMAT_BC3_UNORM_BLOCK:
        return VK_FORMAT_R8G8B8A8_UNORM;
    case VK_FORMAT_BC1_RGB_SRGB_BLOCK:
    case VK_FORMAT_BC1_RGBA_SRGB_BLOCK:
    case VK_FORMAT_BC2_SRGB_BLOCK:
    case VK_FORMAT_BC3_SRGB_BLOCK:
        return VK_FORMAT_R8G8B8A8_SRGB;
    case VK_FORMAT_BC4_UNORM_BLOCK:
        return VK_FORMAT_R8_UNORM;
    case VK_FORMAT_BC4_SNORM_BLOCK:
        return VK_FORMAT_R8_SNORM;
    case VK_FORMAT_BC5_UNORM_BLOCK:
        return VK_FORMAT_R8G8_UNORM;
    case VK_FORMAT_BC5_SNORM_BLOCK:
        return VK_FORMAT_R8G8_SNORM;
    default:
        return VK_FORMAT_UNDEFINED;
    }
}

inline void decode_color(const uint8_t *block, bool bc1, bool punchthrough, uint8_t *out)
{
    unsigned endpoints[2];
    uint8_t palette[4][4] = {};
    for (unsigned i = 0; i < 2; ++i) {
        unsigned v = endpoints[i] = block[2 * i] | (block[2 * i + 1] << 8);
        unsigned r = v >> 11, g = (v >> 5) & 63, b = v & 31;
        palette[i][0] = (r << 3) | (r >> 2);
        palette[i][1] = (g << 2) | (g >> 4);
        palette[i][2] = (b << 3) | (b >> 2);
        palette[i][3] = 255;
    }
    bool three_color = bc1 && endpoints[0] <= endpoints[1];
    for (unsigned c = 0; c < 3; ++c) {
        unsigned a = palette[0][c], b = palette[1][c];
        palette[2][c] = three_color ? (a + b) / 2 : (2 * a + b + 1) / 3;
        palette[3][c] = three_color ? 0 : (a + 2 * b + 1) / 3;
    }
    palette[2][3] = 255;
    palette[3][3] = three_color && punchthrough ? 0 : 255;
    for (unsigned y = 0; y < 4; ++y) {
        unsigned codes = block[4 + y];
        for (unsigned x = 0; x < 4; ++x, codes >>= 2) memcpy(out + 4 * (4 * y + x), palette[codes & 3], 4);
    }
}

inline void decode_block(uint32_t format, const uint8_t *src, uint8_t *out, uint32_t channels)
{
    if (channels < 4) {
        bool signed_channels = format == VK_FORMAT_BC4_SNORM_BLOCK || format == VK_FORMAT_BC5_SNORM_BLOCK;
        for (uint32_t c = 0; c < channels; ++c) {
            if (signed_channels)
                bc::decode_channel<true>(src + c * 8, out + c, channels);
            else
                bc::decode_channel(src + c * 8, out + c, channels);
        }
    } else {
        bool bc1 = format <= VK_FORMAT_BC1_RGBA_SRGB_BLOCK;
        decode_color(src + (bc1 ? 0 : 8), bc1, format >= VK_FORMAT_BC1_RGBA_UNORM_BLOCK, out);
        if (!bc1 && format <= VK_FORMAT_BC2_SRGB_BLOCK) {
            for (int i = 0; i < 16; ++i) out[4 * i + 3] = 17 * ((src[i / 2] >> (4 * (i % 2))) & 15);
        } else if (!bc1) {
            bc::decode_channel(src, out + 3, 4);
        }
    }
}

// Both volume slices and successive array layers advance by the supplied slice pitch.
inline void decode_region(uint32_t format, const uint8_t *src, uint32_t row_pitch, uint32_t slice_pitch, uint32_t width,
                          uint32_t height, uint32_t slices, uint32_t block_bytes, uint32_t channels, uint8_t *dst)
{
    for (uint32_t z = 0; z < slices; ++z) {
        for (uint32_t y = 0; y < height; y += 4) {
            const uint8_t *row = src + size_t(z) * slice_pitch + size_t(y / 4) * row_pitch;
            for (uint32_t x = 0; x < width; x += 4) {
                uint8_t texels[64];
                decode_block(format, row + size_t(x / 4) * block_bytes, texels, channels);
                uint32_t cols = width - x < 4 ? width - x : 4;
                for (uint32_t j = 0; j < 4 && j < height - y; ++j)
                    memcpy(dst + (size_t(y + j) * width + x) * channels, texels + j * 4 * channels, cols * channels);
            }
        }
        dst += size_t(width) * height * channels;
    }
}
} // namespace vulkan_bc
