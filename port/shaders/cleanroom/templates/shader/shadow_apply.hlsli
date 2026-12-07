#include "material_bindings.hlsli"
#include "render_target.hlsli"
#include "shadow_filter.hlsli"
#ifdef pc
SC_BUFFER(9) cbuffer LightingPS CR_SLOT_LightingPS
{
    float4 p_lighting_constant_0, p_lighting_constant_1, p_lighting_constant_2, p_lighting_constant_3;
    float4 p_lighting_constant_4, p_lighting_constant_5, p_lighting_constant_6, p_lighting_constant_7;
    float4 p_lighting_constant_8, p_lighting_constant_9;
};
#else
float4 p_lighting_constant_2 : register(c3);
float4 k_ps_constant_shadow_alpha : register(c11);
#endif
CrAccumOut shadow_apply_ps(
#ifdef pc
    float4 position : SV_Position,
#else
    float2 position : VPOS,
#endif
    float3 world : TEXCOORD0, float2 uv : TEXCOORD1, float3 n : TEXCOORD3,
    float3 shadow : TEXCOORD4, float3 trans : COLOR0, float3 haze : COLOR1)
{
    sc_coverage(uv);
    float depth = max(2*shadow.z-1,0);
    depth *= depth;
    float amount = k_ps_constant_shadow_alpha.x*(1-depth*depth)
                 * max(-dot(normalize(n),normalize(p_lighting_constant_2.xyz)),0);
    float scale = 1;
    if (amount>0.001)
    {
        scale = 1-amount+cr_shadow_filter(shadow)*amount;
        scale *= scale;
    }
    return sc_surface_targets(float4(haze*g_exposure.x,scale),true,false);
}
