#include "../../decorators_fx/vk_binding.hlsli"
#include "../../decorators_fx/effect_render.hlsli"
#include "../../decorators_fx/packed_state.hlsli"

cbuffer ProfileRenderVS : register(b10)
{
#ifdef FX_BEAM
    float4 g_all_state[14], g_strip[8];
#else
    float4 g_all_state[8], g_strip[9];
#endif
    float4 category_blend_mode, category_fog;
};
StructuredBuffer<ProfileRecord> profiles : register(t16);

struct ProfileVertex
{
    float4 position : SV_Position;
    float4 pattern : TEXCOORD0;
    float4 tint : COLOR0;
    float4 haze : COLOR1;
};

ProfileVertex default_vs(uint instance : SV_InstanceID, uint vertex : SV_VertexID)
{
    ProfileVertex o = (ProfileVertex)0;
#ifdef FX_BEAM
    uint profile = vertex / 2, side = vertex & 1;
    uint address = uint(g_strip[profile / 16].x) * 16 + profile % 16;
#else
    uint profile = instance, corner = vertex ^ ((vertex & 2) >> 1);
    uint address = uint(g_strip[1 + profile / 16].x) * 16 + profile % 16;
#endif
    ProfileRecord p = profiles[address];
    float3 center = p.center.xyz;
    float3 ray = normalize(center - FX_EYE);
#ifdef FX_BEAM
    float4 surface = unit_quad(p.surface), size = half_quad(p.sizes);
    float3 direction = g_all_state[12].xyz;
    float3 right = normalize(abs(direction.z) < 0.999 ? cross(direction, float3(0,0,1)) : float3(0,1,0));
    float3 up = normalize(cross(right, direction));
    if (g_all_state[0].x == 0) { right = normalize(cross(ray, direction)); up = normalize(cross(right, direction)); }
    float perimeter = side - 0.5;
    float2 offset = instance == 0 ? float2(perimeter,0) : float2(0,perimeter);
    if (g_all_state[0].x > 1)
    {
        perimeter = (instance + side) / g_all_state[1].x - 0.5;
        float angle = (perimeter + 0.5) * 6.2831853;
        offset = 0.5 * float2(cos(angle), -sin(angle));
    }
    float twist = 6.2831853 * surface.x;
    offset = mul(float2x2(cos(twist), -sin(twist), sin(twist), cos(twist)), offset) * size.x;
    float3 world = center + right * offset.x + up * offset.y;
    float distance = p.center.w * g_all_state[6].x;
    o.pattern = float4(float2(distance,perimeter) * g_all_state[8].xy + float2(0,0.5)
                     + g_all_state[9].xy * g_all_state[10].x, surface.z, 0);
    o.haze.w = surface.y;
    o.tint = unpack_color(p.tint);
    o.tint.rgb *= size.y;
    float4 fade = g_all_state[13];
    if (FX_FLAG(g_all_state[2].x, 5)) o.tint.a *= saturate(fade.x * (length(world - g_all_state[11].xyz) - fade.y));
    if (FX_FLAG(g_all_state[2].x, 6)) o.tint.a *= saturate(fade.z * (acos(saturate(abs(dot(ray, direction)))) - fade.w));
#else
    float2 size = half_pair(p.sizes);
    float3 right = normalize(cross(ray, g_all_state[7].xyz));
    float3 up = cross(right, ray);
    float2 uv = float2(corner == 1 || corner == 2, corner >= 2);
    float sinTheta = length(cross(ray, g_all_state[7].xyz));
    float height = lerp(size.x, g_all_state[5].x, sinTheta);
    float3 world = center + (uv.x - 0.5) * size.x * right + (uv.y - 0.5) * height * up;
    o.pattern = float4(uv.x, 1.0 - uv.y, 0, 0);
    o.tint = unpack_color(p.tint);
    o.tint *= size.y;
    float overlap = sinTheta > 0 ? min(height / (g_all_state[4].x * sinTheta), g_all_state[3].x) : g_all_state[3].x;
    o.tint.a *= lerp(g_all_state[1].x, 1.0, sinTheta) / max(overlap, 1e-6);
#endif
    o.position = mul(float4(world,1), View_Projection);
    if (category_blend_mode.x != category_blend_mode_option_multiply) o.tint.rgb *= luminousExposure.y;
    if (category_fog.x == category_fog_option_on)
    {
        float3 transmittance, haze;
        fx_aerial(FX_EYE, world, transmittance, haze);
        o.tint.rgb *= transmittance;
        if (category_blend_mode.x != category_blend_mode_option_additive && category_blend_mode.x != category_blend_mode_option_multiply)
            o.haze.rgb = haze * fxExposure.x;
    }
    return o;
}
