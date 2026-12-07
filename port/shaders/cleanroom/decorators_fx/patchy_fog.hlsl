//@generate patchy_fog
#include "vk_binding.hlsli"
#include "fx_platform.hlsli"

struct SheetVertex
{
    float4 pos : SV_Position;
    float2 screenRay : TEXCOORD0;
    float4 world : TEXCOORD1;
};

#ifdef VERTEX_SHADER
SheetVertex default_vs(float4 location : POSITION0,
#ifdef pc
                       uint index : SV_VertexID)
#else
                       int index : SV_VertexID)
#endif
{
    const float2 corners[4] = {float2(-1,1), float2(-1,-1), float2(1,-1), float2(1,1)};
    SheetVertex o;
    o.pos = mul(location, View_Projection);
    o.screenRay = corners[index % 4];
    o.world = float4(location.xyz / location.w, 1);
    return o;
}
#endif

#ifdef PIXEL_SHADER
#ifdef pc
FX_VK(20) cbuffer PatchyFogPS {
    float4 zUnpack, basis, density, eye, window;
    float4 atmosphere_constant_0, atmosphere_constant_1, atmosphere_constant_2;
    float4 atmosphere_constant_3, atmosphere_constant_5, atmosphere_constant_extra;
};
FX_VK(21) cbuffer PatchyFogSheetPS { float4 opacity[2], planes[2], rect[8]; };
#else
float4 zUnpack : register(c32);
float4 basis : register(c33);
float4 density : register(c34);
float4 eye : register(c35);
float4 window : register(c36);
float4 opacity[2] : register(c40);
float4 planes[2] : register(c42);
float4 rect[8] : register(c44);
float4 atmosphere_constant_0 : register(c233);
float4 atmosphere_constant_1 : register(c234);
float4 atmosphere_constant_2 : register(c235);
float4 atmosphere_constant_3 : register(c236);
float4 atmosphere_constant_5 : register(c238);
float4 atmosphere_constant_extra : register(c239);
#endif
FX_TEX(tex_noise, 0);
FX_TEX(tex_scene_depth, 1);

float sheet_density(int i, float2 corner)
{
    float4 r = rect[i];
    float2 uv = r.xy + corner.x * r.z * basis.xy + corner.y * r.w * basis.zw;
    float n = FX_READ(tex_noise, uv).r;
    return n * n;
}

CrAccumOut default_ps(SheetVertex s)
{
    float2 coord = s.screenRay.xy;
    float2 uv = window.xy + coord * window.zw;
#if defined(pc) && !defined(SC_PORT_RETAIL)
    uv = clamp(ps_global_viewport_top_left_pixel * ps_global_render_pixel_size + uv * ps_global_viewport_res_multipliers,
               ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
#endif
    float2 hom = zUnpack.xy * FX_READ(tex_scene_depth, uv).r + zUnpack.zw;
    float depth = hom.x / -hom.y;
    float3 direction = normalize(s.world - eye).xyz;
    float optical = 0;
    [unroll] for (int i = 0; i < 2; ++i)
    {
        float4 distances = planes[i];
        float4 visibility = saturate(1 - exp(-(depth - distances) * density.z)) * opacity[i];
        float4 height = direction.z * distances + eye.z;
        visibility *= min(1, exp(density.y * (density.x - height)));
        float4 noise;
        [unroll] for (int j = 0; j < 4; ++j)
            noise[j] = sheet_density(i * 4 + j, coord);
        optical += dot(visibility, noise);
    }
    float mu = dot(direction, atmosphere_constant_0.xyz);
    float alpha = 1 - exp2(-atmosphere_constant_3.x * optical);
    float3 haze = atmosphere_constant_1.xyz * (atmosphere_constant_5.xyz * pow(abs(atmosphere_constant_2.w - atmosphere_constant_extra.x * mu), -1.5)) * alpha;
    return fx_accumulate(float4(haze * g_exposure.x, alpha));
}
#endif
