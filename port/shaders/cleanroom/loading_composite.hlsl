//@generate screen
//@function ps 4d2569a77784d6f7
cbuffer MaterialParameters : register(b10) { float4 MP_composite_control; bool MP_p_ls_composite_mode, MP_p_ls_oldframe_mode; };
Texture2D<float4> LocalTexture_source_sampler : register(t0);
SamplerState LocalSampler_source_sampler : register(s0);

float4 default_ps(float2 uv : TEXCOORD0) : SV_Target
{
    float4 sample = LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv);
    if (MP_p_ls_oldframe_mode) return sample;
    if (!MP_p_ls_composite_mode) return float4(sample.a * MP_composite_control.rgb, 1);
    float lightness = pow(abs(sample.r), MP_composite_control.z);
    float chroma = (1 - abs(2 * lightness - 1)) * MP_composite_control.y;
    float3 hue = saturate(abs(frac(MP_composite_control.x + float3(0, 2.0/3, 1.0/3)) * 6 - 3) - 1);
    return float4(lightness + chroma * (hue - 0.5), 1);
}
