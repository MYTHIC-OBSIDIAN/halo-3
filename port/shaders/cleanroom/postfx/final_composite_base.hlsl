//@generate screen
//@stages vs ps
#include "postfx.hlsli"

#ifdef PIXEL_SHADER
#include "postprocess_constants.hlsli"
#ifdef pc
PF_BUFFER(FinalCompositePS, 15)
{
    float4 intensity, tone_curve_constants, player_window_constants, bloom_sampler_xform, cg_blend_factor;
};
PF_BUFFER(FinalCompositeDOFPS, 16) { float4 depth_constants, depth_constants2; };
#define PF_VOLUME(name, slot) Texture3D<float4> LocalTexture_##name : register(t##slot); SamplerState LocalSampler_##name : register(s##slot)
#define PF_LOOKUP(name, xyz) PF_READ(name, xyz)
#else
float4 intensity : register(c2);
float4 tone_curve_constants : register(c3);
float4 player_window_constants : register(c4);
float4 bloom_sampler_xform : register(c5);
float4 cg_blend_factor : register(c6);
float4 depth_constants : register(c6);
float4 depth_constants2 : register(c7);
#define PF_VOLUME(name, slot) sampler3D name : register(s##slot)
#define PF_LOOKUP(name, xyz) tex3D(name, xyz)
#endif
PF_TEXTURE(surface_sampler, 0);
PF_TEXTURE(dark_surface_sampler, 1);
PF_TEXTURE(bloom_sampler, 2);
PF_TEXTURE(depth_sampler, 3);
PF_TEXTURE(blur_sampler, 4);
PF_TEXTURE(blur_grade_sampler, 5);
PF_VOLUME(color_grading0, 6);
PF_VOLUME(color_grading1, 7);

float3 sceneColor(float2 uv
#ifdef PF_FOCUS
    , bool decodeSharp
#endif
)
{
#ifdef PF_FOCUS
    float3 soft = PF_VIEW_READ(blur_sampler, 4, uv).rgb;
#endif
    float4 sharp = PF_VIEW_READ(surface_sampler, 0, uv);
#ifdef PF_FOCUS
    if (decodeSharp)
        sharp.rgb *= sharp.rgb;
    float deviceZ = PF_VIEW_READ(depth_sampler, 3, uv).r;
    float distance = 1.0 / (depth_constants.x + deviceZ * depth_constants.y);
    float maxRadius = depth_constants2.y;
    float defocus = max(abs(distance - depth_constants.z) - depth_constants2.x, 0);
    float radius = min(defocus * depth_constants.w, maxRadius);
    return lerp(sharp.rgb, soft, radius * radius);
#elif defined(PF_DUAL_EXPOSURE)
#if !defined(pc) || defined(SC_PORT_RETAIL)
    if (LDR_gamma2)
        sharp.rgb *= sharp.rgb;
#endif
    float4 dim = PF_VIEW_READ(dark_surface_sampler, 1, uv);
    if (HDR_gamma2)
        dim.rgb *= dim.rgb;
    dim *= g_exposure.y;
#if defined(pc) && !defined(SC_PORT_RETAIL)
    dim *= step(dim, 1);
#endif
    return max(sharp.rgb, dim.rgb);
#else
    return sharp.rgb;
#endif
}

#ifdef PF_CUBIC_BLOOM
#include "../cleanroom_filter.hlsli"
#include "../precision.hlsli"
#ifdef pc
PF_OFFSET_READER(bloomTap, bloom_sampler, 2)

float4 splineAxis(float t)
{
    float4 basis;
    float2 nearPair = float2(t, 1 - t);
    basis.yz = (4.0 + (nearPair * 3.0 - 6.0) * nearPair * nearPair) / 6.0;
    float2 farWeight = nearPair.yx;
    basis.xw = farWeight * farWeight * farWeight / 6.0;
    return basis;
}

float4 readBloom(float2 uv)
{
    uint width, height;
    LocalTexture_bloom_sampler.GetDimensions(width, height);
    float2 f = frac(uv * float2(width, height));
    cr_half4 wx = (cr_half4)splineAxis(f.x);
    cr_half4 rows[4];
    [unroll]
    for (int y = 0; y < 4; ++y)
    {
        int row = y - 2;
        cr_half4 a = (cr_half4)bloomTap(uv, int2(-2, row));
        cr_half4 b = (cr_half4)bloomTap(uv, int2(-1, row));
        cr_half4 c = (cr_half4)bloomTap(uv, int2(0, row));
        cr_half4 d = (cr_half4)bloomTap(uv, int2(1, row));
        rows[y] = wx.x * a + wx.y * b + wx.z * c + wx.w * d;
    }
    cr_half4 wy = (cr_half4)splineAxis(f.y);
    return wy.x * rows[0] + wy.y * rows[1] + wy.z * rows[2] + wy.w * rows[3];
}
#else
CR_DEFINE_FILTER_4X4(readBloom, bloom_sampler, unused, cr_bspline_weights)
#endif
#else
float4 readBloom(float2 uv)
{
#ifdef pc
    return PF_VIEW_READ(bloom_sampler, 2, uv);
#else
    float4 color;
    asm { tfetch2D color, uv, bloom_sampler, MinFilter=linear, MagFilter=linear };
    return color;
#endif
}
#endif

float3 applyGrade(float3 light)
{
    float3 corrected = mul(float4(light, 1), ps_postprocess_hue_saturation_matrix);
    float level = dot(corrected, 0.333);
#ifdef pc
    if (level > 0)
#endif
        corrected *= pow(level, ps_postprocess_contrast.x) / level;
    float3 x = min(corrected, tone_curve_constants.x);
    float3 curve = ((x * tone_curve_constants.w + tone_curve_constants.z) * x + tone_curve_constants.y) * x;
#ifdef SC_PORT_RETAIL
    return curve;
#else
    // The centers of the end cells of the 16^3 LUT represent black and white.
    float3 coord = curve * (15.0 / 16.0) + 1.0 / 32.0;
    float3 a = PF_LOOKUP(color_grading0, coord).rgb;
    float3 b = PF_LOOKUP(color_grading1, coord).rgb;
    return lerp(a, b, cg_blend_factor.x);
#endif
}

float4 default_ps(PF_PIXEL_POSITION pixel : PF_RASTER_SEMANTIC, float2 uv : TEXCOORD0) : PF_TARGET
{
#ifdef PF_FOCUS
    float3 scene = sceneColor(uv, LDR_gamma2);
#else
    float3 scene = sceneColor(uv);
#endif
    float4 bloom = readBloom(pf_transform(uv, bloom_sampler_xform));
#if defined(pc) && !defined(PF_ZOOM) && !defined(SC_PORT_RETAIL)
    float3 light = scene + bloom.rgb;
#else
    float3 light = scene * bloom.a + bloom.rgb;
#endif
#ifdef PF_ZOOM
    float2 localUV = (uv - player_window_constants.xy) / player_window_constants.zw;
    float mask = PF_VIEW_READ(blur_grade_sampler, 5, localUV).b;
    [branch]
    if (mask > 0.01)
    {
        float3 halo = bloom.rgb * (intensity.z * bloom.a + 1);
        light = lerp(light, halo, mask);
        light = lerp(light, bloom.rgb * intensity.z, mask);
    }
#endif
    float3 color = applyGrade(light);
    return float4(color, sqrt(dot(color, float3(0.299, 0.587, 0.114))));
}
#endif
