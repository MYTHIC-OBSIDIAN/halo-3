// port/sdk/d3d/edram_decode_7e3.hlsl: the reverse EDRAM alias of a 2_10_10_10 (unorm) render target read back
// through a 2_10_10_10_FLOAT (7e3) header (e.g. Halo 3's Cortana/Gravemind screen effect draws chud_cortana_composite
// to surface 67 (2_10_10_10) at EDRAM base 1216 and then switches back to surface 1 (2_10_10_10_FLOAT)).
//
// Each 10-bit unorm channel in source holds a 7e3 codeword (3-bit exponent, bias 3; 7-bit mantissa; 2-bit alpha).
// Decodes the 10-bit codeword back into linear float for the R16G16B16A16_SFLOAT target (bit-exact inverse of
// edram_7e3.hlsl for all 1024 codewords).
//
// Built into edram_decode_7e3_spirv.h (do not edit that file by hand):
//   dxc -spirv -T cs_6_0 -E main -fspv-target-env=vulkan1.3 -O3 port/sdk/d3d/edram_decode_7e3.hlsl -Fo <out>.spv
//   od -An -tx4 -v <out>.spv  (one 0x...u word per entry)

#include "helper_binding.hlsli"

XE_VK([[vk::binding(0, 0)]]) Texture2D<float4> source : register(t0);
XE_VK([[vk::binding(1, 0)]] [[vk::image_format("rgba16f")]]) RWTexture2D<float4> destination : register(u0);

float decode_7e3(uint code)
{
    const uint exp = (code >> 7) & 7u;
    const uint mant = code & 0x7fu;
    if (exp == 0u)
        return float(mant) * (1.0f / 512.0f);
    return asfloat(((exp + 124u) << 23) | (mant << 16));
}

[RootSignature(XE_HELPER_ROOT_SIGNATURE)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    uint width, height;
    destination.GetDimensions(width, height);
    if (id.x >= width || id.y >= height)
        return;
    const float4 color = source.Load(int3(id.xy, 0));
    const uint3 codes = uint3(round(saturate(color.rgb) * 1023.0f)) & 0x3ffu;
    destination[id.xy] = float4(decode_7e3(codes.r), decode_7e3(codes.g), decode_7e3(codes.b), color.a);
}
