// Cleanroom decal pixel ubershader (compiled as 1-RT and 2-RT buckets).
// Matches templates/small/decal.fx bit-for-bit using MP_uber_opts.
#define TPL_DECAL
#include "../small/tpl_abi.hlsli"
#include "../small/emblem.hlsli"

// Material textures at t2..t5 (emblem uses t0..t1).
Texture2D<float4> MT_u2d_0 : register(t2);
SamplerState MS_u2d_0 : register(s2);
Texture2D<float4> MT_u2d_1 : register(t3);
SamplerState MS_u2d_1 : register(s3);
Texture2D<float4> MT_u2d_2 : register(t4);
SamplerState MS_u2d_2 : register(s4);
#if UBER_DECAL_2RT
Texture2D<float4> MT_u2d_bump : register(t5);
SamplerState MS_u2d_bump : register(s5);
#endif

cbuffer MaterialParameters : register(b10)
{
    uint4 MP_uber_opts;
    float4 MP_base_map_xform;
    float4 MP_antialias_tweak;
    float4 MP_vector_sharpness;
    float4 MP_primary_change_color;
    float4 MP_secondary_change_color;
    float4 MP_tertiary_change_color;
    float4 MP_tint_color;
    float4 MP_intensity;
    float4 MP_modulation_factor;
#if UBER_DECAL_2RT
    float4 MP_bump_map_xform;
#endif
};

struct DecalInput
{
    float4 position : TPL_POSITION;
    TPL_CLIP
    float4 coords : TEXCOORD0;
    float depth : TEXCOORD1;
#if UBER_DECAL_2RT
    float3 tangent : TEXCOORD2;
    float3 bitangent : TEXCOORD3;
    float3 normal : TEXCOORD4;
#endif
};

float4 decal_ink_uber(float4 coords, uint albedo)
{
    if (albedo == 4) // emblem_change_color
    {
        return badge_color(coords.zw);
    }
    if (albedo == 5) // change_color
    {
        float4 mask = MT_u2d_0.SampleBias(MS_u2d_0, coords.zw, ps_global_mip_bias);
        float3 primary = (1 - mask.r) + mask.r * MP_primary_change_color.rgb;
        float3 secondary = (1 - mask.g) + mask.g * MP_secondary_change_color.rgb;
        float3 combined = primary * secondary;
        float3 tertiary = (1 - mask.b) + mask.b * MP_tertiary_change_color.rgb;
        return float4(combined * tertiary, mask.a);
    }
    if (albedo == 8) // vector_alpha
    {
        float2 uv = coords.zw;
        float3 color = MT_u2d_0.Sample(MS_u2d_0, material_uv(uv, MP_base_map_xform)).rgb;
        float distance = MT_u2d_1.Sample(MS_u2d_1, uv).g - 0.5;
        float2 dx = ddx(uv), dy = ddy(uv);
        float footprint = sqrt(dot(dx, dx) + dot(dy, dy));
        float sharpness = min(MP_vector_sharpness.x, max(1, MP_antialias_tweak.x / max(footprint, 1e-8)));
        return float4(color, saturate(distance * sharpness + 0.5));
    }
    float bias = ps_global_mip_bias;
    float4 sample_color = MT_u2d_0.SampleBias(MS_u2d_0, coords.zw, bias);
    bool has_alpha = (albedo == 2 || albedo == 3 || albedo == 6);
    bool paletted = (albedo == 1 || albedo == 2);
    float alpha = sample_color.a;
    if (has_alpha)
    {
        float2 alpha_uv = (albedo == 6) ? coords.xy : coords.zw;
        alpha = MT_u2d_1.SampleBias(MS_u2d_1, alpha_uv, bias).a;
    }
    if (paletted)
    {
        float2 row = float2(sample_color.r, 0);
        sample_color = MT_u2d_2.Sample(MS_u2d_2, row);
    }
    if (has_alpha)
        sample_color.a = alpha;
    return sample_color;
}

float4 faded_decal_uber(float4 ink, uint albedo, uint blend, bool rpass, bool spec, bool bump)
{
    if (blend == 1) // additive
        ink.rgb *= fade;
    else if (blend == 2) // multiply
        ink.rgb = lerp(1, ink.rgb, fade);
    else if (blend == 4) // double_multiply
        ink.rgb = lerp(0.5, ink.rgb, fade);

    if (albedo == 8) // vector_alpha
    {
        if (blend == 10 && !rpass)
            ink.rgb *= ink.a;
        ink *= fade;
    }
    else
    {
        if (bump || spec || blend == 3 || blend >= 7)
            ink.a *= fade;
        if (blend == 10)
        {
            ink.rgb *= ink.a;
            ink.rgb *= fade;
        }
    }
    return ink;
}

#if UBER_DECAL_2RT
TargetPair accumulation_uber(float4 rgba, uint blend)
{
    TargetPair dst;
    bool mult = (blend == 2 || blend == 4);
    if (mult)
    {
        dst.first = rgba * g_exposure.w;
        dst.second = rgba * g_exposure.z;
    }
    else
    {
        if (blend == 10)
            rgba.rgb *= rgba.a;
        dst.first = float4(rgba.rgb, rgba.a * g_exposure.w);
        dst.second = float4(rgba.rgb / g_exposure.y, rgba.a * g_exposure.z);
        if (LDR_gamma2) dst.first.rgb = encode_gamma(dst.first.rgb);
        if (HDR_gamma2) dst.second.rgb = encode_gamma(dst.second.rgb);
    }
    return dst;
}

float3 material_normal_uber(float2 uv, float3x3 basis)
{
    float2 coord = material_uv(uv, MP_bump_map_xform);
    float2 xy = MT_u2d_bump.SampleBias(MS_u2d_bump, coord, ps_global_mip_bias).xy;
    float2 square = xy * xy;
    float height = sqrt(1 - min(square.x + square.y, 1));
    return normalize(mul(normalize(float3(xy, height)), basis));
}
#endif

#if UBER_DECAL_2RT
TargetPair default_ps(DecalInput input)
#else
float4 default_ps(DecalInput input) : SV_Target0
#endif
{
    uint w0 = MP_uber_opts.x;
    uint albedo = w0 & 0xf;
    uint blend = (w0 >> 4) & 0xf;
    bool rpass = ((w0 >> 8) & 1) != 0;
    bool spec = ((w0 >> 9) & 1) != 0;
    bool bump = ((w0 >> 10) & 3) != 0;
    uint tint = (w0 >> 12) & 0x3;

    float2 bounds = input.coords.xy;
    clip(float4(bounds, 1 - bounds));
    float4 ink = decal_ink_uber(input.coords, albedo);

    if (tint != 0)
    {
        float weight = 0;
        if (tint == 2 || tint == 3)
        {
            float brightness = (1.0 / 1.7320508) * length(ink.rgb);
            weight = (tint == 2) ? (MP_modulation_factor.x * brightness) : brightness;
        }
        ink.rgb *= lerp(MP_tint_color.rgb, 1, weight) * MP_intensity.x;
    }

#if UBER_DECAL_2RT
    if (rpass)
    {
        if (blend == 1 || blend == 8) // additive || add_src_times_srcalpha
            ink.rgb *= g_alt_exposure.y;
        else if (blend != 2 && blend != 4) // !multiply && !double_multiply
            ink.rgb *= g_exposure.x;
    }
#endif

    ink = faded_decal_uber(ink, albedo, blend, rpass, spec, bump);

#if UBER_DECAL_2RT
    if (rpass)
        return accumulation_uber(ink, blend);
    float3x3 basis = float3x3(input.tangent, input.bitangent, input.normal);
    return surface_buffers(ink, material_normal_uber(input.coords.zw, basis));
#else
    return ink;
#endif
}
