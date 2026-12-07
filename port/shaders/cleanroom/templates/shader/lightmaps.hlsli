#ifndef CR_LIGHTMAPS
#define CR_LIGHTMAPS
#if CR_PASS == 3
#ifdef pc
SC_BUFFER(13) cbuffer LightmapCompressPS CR_SLOT_LightmapCompressPS
{
    float4 p_lightmap_compress_constant_0,p_lightmap_compress_constant_1,p_lightmap_compress_constant_2;
};
Texture2DArray<float4> GlobalTexture_lightprobe_texture_array : register(t13);
Texture2DArray<float4> GlobalTexture_dominant_light_intensity_map : register(t14);
SamplerState GlobalSampler_lightprobe_texture_array : register(s13);
SamplerState GlobalSampler_dominant_light_intensity_map : register(s14);
#define CR_SLICE(n,uv,i) GlobalTexture_##n.Sample(GlobalSampler_##n,float3(uv,i))
#else
float4 p_lightmap_compress_constant_0 : register(c210);
float4 p_lightmap_compress_constant_1 : register(c211);
sampler lightprobe_texture_array : register(s12);
sampler dominant_light_intensity_map : register(s13);
float4 cr_slice(sampler source,float2 uv,float layer)
{
    float3 coord = float3(uv,0);
    float4 value;
    asm { tfetch3D value,coord,source,OffsetZ=layer };
    return value;
}
#define CR_SLICE(n,uv,i) cr_slice(n,uv,(i)+0.5)
#endif
float3 cr_probe_pair(float4 hi,float4 lo,float range)
{
    return ((hi.rgb+lo.rgb)*2-2)*(hi.a*lo.a*range);
}
#endif

#if SC_STATIC
#if !defined(pc)
float4 crSH[10] : register(c1);
float3 k_ps_dominant_light_direction : register(c11);
float3 k_ps_dominant_light_intensity : register(c13);
#else
SC_BUFFER(17) cbuffer DominantLightPS {float4 k_ps_dominant_light_direction,k_ps_dominant_light_intensity;};
#endif

void cr_read_probe(CrLightingVaryings input, out CrProbe p, out CrSun sun)
{
    p = (CrProbe)0;
#if CR_PASS == 3 || CR_PASS == 4
#if CR_PASS == 3
    float2 uv = input.chart.xy;
    float3 coefficients[4];
    [unroll] for (int i=0;i<4;++i)
    {
        float scale = i == 3 ? p_lightmap_compress_constant_1.x : p_lightmap_compress_constant_0[i];
        coefficients[i] = cr_probe_pair(CR_SLICE(lightprobe_texture_array,uv,2*i),
                                        CR_SLICE(lightprobe_texture_array,uv,2*i+1),scale);
    }
    p.dc = coefficients[0];
    p.gradient = transpose(float3x3(coefficients[3],coefficients[1],-coefficients[2]));
    sun.energy = cr_probe_pair(CR_SLICE(dominant_light_intensity_map,uv,0),
        CR_SLICE(dominant_light_intensity_map,uv,1),p_lightmap_compress_constant_1.y);
#else
    p.dc = float3(input.red.x,input.green.x,input.blue.x);
    p.gradient = float3x3(input.red.wyz,input.green.wyz,input.blue.wyz);
    [unroll] for (int j=0;j<3;++j) p.gradient[j].z *= -1;
    sun.energy = input.sun;
#endif
    float3 dir = -mul(float3(0.212656,0.715158,0.0721856),p.gradient);
#if (CR_PASS == 3 || CR_PASS == 4) && defined(pc)
    sun.dir = dot(dir,dir)>0 ? normalize(dir) : 0;
#else
    sun.dir = normalize(dir);
#endif
#else
#ifdef pc
    p.dc = p_lighting_constant_0.rgb;
    p.gradient = float3x3(p_lighting_constant_1.xyz,p_lighting_constant_2.xyz,p_lighting_constant_3.xyz);
    p.mixed = float3x3(p_lighting_constant_4.xyz,p_lighting_constant_5.xyz,p_lighting_constant_6.xyz);
    p.diagonal = float3x4(p_lighting_constant_7,p_lighting_constant_8,p_lighting_constant_9);
#else
    p.dc = crSH[0].rgb;
    p.gradient = float3x3(crSH[1].xyz,crSH[2].xyz,crSH[3].xyz);
    p.mixed = float3x3(crSH[4].xyz,crSH[5].xyz,crSH[6].xyz);
    p.diagonal = float3x4(crSH[7],crSH[8],crSH[9]);
#endif
    sun.dir = k_ps_dominant_light_direction.xyz;
    sun.energy = k_ps_dominant_light_intensity.xyz;
#endif
}
#endif
#endif
