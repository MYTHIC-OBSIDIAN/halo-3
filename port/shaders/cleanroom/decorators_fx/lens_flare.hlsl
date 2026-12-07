//@generate screen
#include "vk_binding.hlsli"
#include "fx_platform.hlsli"

#ifdef VERTEX_SHADER
#ifdef pc
FX_VK(15) cbuffer LensFlareVS { float4 pivot, extent, originLimits, axisPair; };
#else
float4 pivot : register(c240);
float4 extent : register(c241);
#endif

void default_vs(CrScreenVertIn v, out float4 position : SV_Position, out float2 uv : TEXCOORD0)
{
    float s, c;
    sincos(pivot.z, s, c);
    float2 quad = v.pos * extent.xy;
    float2 axis = float2(dot(float2(c, s), quad), dot(float2(-s, c), quad));
    position.xy = axis * extent.z + pivot.xy;
    position.zw = 1;
    uv = v.uv;
}
#endif

#ifdef PIXEL_SHADER
FX_TEX(source_sampler, 0);
#ifdef pc
FX_VK(16) cbuffer LensFlarePS { float4 curve, flareColor; float legacy; };
#else
float4 curve : register(c50);
float4 flareColor : register(c51);
float4 g_alt_exposure : register(c12);
#endif

float4 default_ps(FX_SCREEN, float2 uv : TEXCOORD0) : SV_Target0
{
#ifdef pc
    uv = cr_remap_viewport_uv(uv, 1u);
#endif
    float4 sprite = FX_READ(source_sampler, uv);
    float4 center = pow(sprite, curve.y) * sprite;
    float4 radiance = center * curve.x + sprite * flareColor;
    return radiance * (flareColor.w * g_alt_exposure.y * CR_POST_SCALE.x * curve.z);
}
#endif
