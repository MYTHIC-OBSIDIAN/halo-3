// Cleanroom Halo 3 shader ABI definitions (register layouts & platform helpers).
// Written from scratch against the engine's constant-buffer and sampler register ABI.
#ifndef CLEANROOM_ABI_HLSLI
#define CLEANROOM_ABI_HLSLI

#if defined(pc)

cbuffer GlobalPS
{
#include "global_pixel_fields.hlsli"
};

cbuffer ExposurePS
{
    float4 g_exposure;
    float4 g_alt_exposure;
};

cbuffer PostProcessPS
{
    float4   ps_postprocess_pixel_size;
    float4   ps_postprocess_scale;
    float4x3 ps_postprocess_hue_saturation_matrix;
    float4   ps_postprocess_contrast;
};

float2 cr_remap_viewport_uv(float2 uv, uint slot_bit)
{
    bool do_remap = (ps_global_is_texture_in_viewport_flags & slot_bit) != 0u;
    float2 base_offset = ps_global_viewport_top_left_pixel * ps_global_render_pixel_size;
    [branch]
    if (do_remap)
    {
        uv = clamp(base_offset + uv * ps_global_viewport_res_multipliers, ps_global_viewport_bounds_uv.xy, ps_global_viewport_bounds_uv.zw);
    }
    return uv;
}

#define CR_DECL_SAMPLER_2D(name, reg) \
    Texture2D<float4> LocalTexture_##name : register(t##reg); \
    SamplerState      LocalSampler_##name : register(s##reg)

#define CR_SAMPLE_2D_REG(name, reg, uv) (LocalTexture_##name.Sample(LocalSampler_##name, cr_remap_viewport_uv((uv), (1u << (reg)))))
#define CR_SAMPLE_2D(name, uv) (LocalTexture_##name.Sample(LocalSampler_##name, cr_remap_viewport_uv((uv), 1u)))
#define CR_SAMPLE_2D_OFFSET(name, uv, ox, oy) (LocalTexture_##name.Sample(LocalSampler_##name, cr_remap_viewport_uv((uv) + float2((float)(ox), (float)(oy)) * CR_POST_PIXEL_SIZE.xy, 1u)))

cbuffer ViewVS
{
    float4x4 View_Projection;
    float4x4 View;
    float4x2 Screen;
    float4   v_clip_plane;
    float    vs_total_time;
    float3   vs_total_time_pad;
    bool     v_always_true;
};

cbuffer SkinningVS : register(b12)
{
    float4 Nodes[70][3];
};

cbuffer LightingPS
{
    float4 p_lighting_constant_0;
    float4 p_lighting_constant_1;
    float4 p_lighting_constant_2;
    float4 p_lighting_constant_3;
    float4 p_lighting_constant_4;
    float4 p_lighting_constant_5;
    float4 p_lighting_constant_6;
    float4 p_lighting_constant_7;
    float4 p_lighting_constant_8;
    float4 p_lighting_constant_9;
};

cbuffer MiscPS
{
    float2 texture_size;
    float2 texture_size_pad;
    float4 dynamic_environment_blend;
    float4 p_render_debug_mode;
    float  p_shader_pc_specular_enabled;
    float3 p_shader_pc_specular_enabled_pad;
    float  p_shader_pc_albedo_lighting;
    float3 p_shader_pc_albedo_lighting_pad;
    bool   LDR_gamma2;
    bool   HDR_gamma2;
    bool   actually_calc_albedo;
    bool   p_lightmap_compress_constant_using_dxt;
    float  ps_total_time;
    float3 ps_total_time_pad;
};

#define CR_DARK_MULT (g_exposure.y)
#define CR_POST_SCALE (ps_postprocess_scale)
#define CR_POST_PIXEL_SIZE (ps_postprocess_pixel_size)

#else // Xenon (Xbox 360 / XDK fxc)

#if defined(VERTEX_SHADER)
float4x4 View_Projection : register(c0);
float4   Nodes[70 * 3]   : register(c16);
#else
float4 g_exposure            : register(c0);
float4 cr_post_pixel_size    : register(c1);
float4 cr_post_scale         : register(c2);
float4 p_lighting_constant_0 : register(c1);
float4 p_lighting_constant_1 : register(c2);
bool   LDR_gamma2            : register(b14);
bool   HDR_gamma2            : register(b15);
#endif

#define CR_DARK_MULT (g_exposure.y)
#define CR_POST_SCALE (cr_post_scale)
#define CR_POST_PIXEL_SIZE (cr_post_pixel_size)

#endif // pc

struct CrScreenVertIn
{
    float2 pos   : POSITION0;
    float2 uv    : TEXCOORD0;
    float4 color : COLOR0;
};

struct CrScreenIn
{
    float4 pos : SV_Position;
    float2 uv  : TEXCOORD0;
};

struct CrScreenColorIn
{
    float4 pos   : SV_Position;
    float2 uv    : TEXCOORD0;
    float4 color : TEXCOORD1;
};

#if defined(pc)
#define CR_VPOS_ARG
#define CR_VPOS_XY(in_struct) ((in_struct).pos.xy)
#else
#define CR_VPOS_ARG , float2 cr_vpos_in : VPOS
#define CR_VPOS_XY(in_struct) (cr_vpos_in)
#endif

float2 cr_xform_uv(float2 uv, float4 xform)
{
    return uv * xform.xy + xform.zw;
}

struct CrAccumOut
{
    float4 ldr : SV_Target0;
    float4 hdr : SV_Target1;
};

#if defined(PIXEL_SHADER)
CrAccumOut cr_encode_accum_mrt(float4 linear_rgba)
{
    CrAccumOut out_rt;
    linear_rgba.rgb = max(linear_rgba.rgb, 0.0f);
    out_rt.ldr.rgb = linear_rgba.rgb;
    out_rt.ldr.a   = g_exposure.w;
    out_rt.hdr.rgb = linear_rgba.rgb / g_exposure.y;
    out_rt.hdr.a   = g_exposure.z;

    if (LDR_gamma2)
    {
#if defined(pc)
        out_rt.ldr.rgb = (out_rt.ldr.rgb <= 0.0f) ? 0.0f : sqrt(out_rt.ldr.rgb);
#else
        out_rt.ldr.rgb = sqrt(out_rt.ldr.rgb);
#endif
    }
    if (HDR_gamma2)
    {
#if defined(pc)
        out_rt.hdr.rgb = (out_rt.hdr.rgb <= 0.0f) ? 0.0f : sqrt(out_rt.hdr.rgb);
#else
        out_rt.hdr.rgb = sqrt(out_rt.hdr.rgb);
#endif
    }
    return out_rt;
}

float3 cr_decode_accum_mrt(float4 ldr, float4 hdr)
{
    if (LDR_gamma2)
    {
        ldr.rgb *= ldr.rgb;
    }
    if (HDR_gamma2)
    {
        hdr.rgb *= hdr.rgb;
    }
    return max(ldr.rgb, hdr.rgb * g_exposure.y);
}
#endif

#if !defined(pc)
#define CR_DEFINE_OFFSET_FETCH_LINEAR(fn_name, smp_var) \
float4 fn_name(float2 uv, float ox, float oy) \
{ \
    float4 res; \
    asm { \
        tfetch2D res, uv, smp_var, MinFilter = linear, MagFilter = linear, OffsetX = ox, OffsetY = oy \
    }; \
    return res; \
}

#define CR_DEFINE_OFFSET_FETCH_POINT(fn_name, smp_var) \
float4 fn_name(float2 uv, float ox, float oy) \
{ \
    float4 res; \
    asm { \
        tfetch2D res, uv, smp_var, MinFilter = point, MagFilter = point, OffsetX = ox, OffsetY = oy \
    }; \
    return res; \
}
#endif

#endif // CLEANROOM_ABI_HLSLI
