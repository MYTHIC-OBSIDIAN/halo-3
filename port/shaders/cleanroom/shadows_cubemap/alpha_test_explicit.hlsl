//@generate world
#include "explicit_abi.hlsli"

struct CutoutRaster
{
    float4 clip_position : SV_Position;
    float2 uv : TEXCOORD0;
    float3 transmission : COLOR0;
    float3 fog : COLOR1;
};

#ifdef VERTEX_SHADER
#ifdef pc
VK_SLOT(3) cbuffer AtmosphereVS
{
    float4 v_atmosphere_constant_0;
    float4 v_atmosphere_constant_1;
    float4 v_atmosphere_constant_2;
    float4 v_atmosphere_constant_3;
    float4 v_atmosphere_constant_4;
    float4 v_atmosphere_constant_5;
    float4 v_atmosphere_constant_extra;
};
VK_SLOT(16) cbuffer AlphaTestShaderVS { float4 lighting; };
#else
float4 v_atmosphere_constant_0 : register(c233);
float4 v_atmosphere_constant_1 : register(c234);
float4 v_atmosphere_constant_2 : register(c235);
float4 v_atmosphere_constant_3 : register(c236);
float4 v_atmosphere_constant_4 : register(c237);
float4 v_atmosphere_constant_5 : register(c238);
float4 lighting : register(c229);
#endif

float3 extinction_at(float2 density)
{
    return exp2(-(v_atmosphere_constant_2.rgb * density.y + v_atmosphere_constant_3.rgb * density.x));
}

float layer_density(float eye, float height, float scale, float travel, float dz)
{
    return -(eye - exp2(-height / scale)) * travel * scale / dz;
}

float3 fog_transmission(float3 endpoint)
{
    float limit = v_atmosphere_constant_1.w;
    float3 rgb;
    if (limit < 0)
        return 1;
    float3 path = camera_origin - endpoint;
    float travel = min(max(sqrt(dot(path, path)) + v_atmosphere_constant_0.w, 0), limit);
    float2 heights;
    heights.x = max(camera_origin.z - v_atmosphere_constant_3.w, 0);
    heights.y = max(endpoint.z - v_atmosphere_constant_3.w, 0);
    float dz = heights.x - heights.y;
    bool height_varies = dz * dz > 0.001;
    heights *= log2(exp(1.0));
    float eye_first = exp2(-heights.x / v_atmosphere_constant_4.w);
    float eye_second = exp2(-heights.x / v_atmosphere_constant_5.w);
    if (height_varies)
    {
        float depth_first = layer_density(eye_first, heights.y, v_atmosphere_constant_4.w, travel, dz);
        float depth_second = layer_density(eye_second, heights.y, v_atmosphere_constant_5.w, travel, dz);
        rgb = extinction_at(float2(depth_first, depth_second));
    }
    else
        rgb = extinction_at(float2(eye_first * travel, eye_second * travel));
    return rgb;
}

CutoutRaster default_vs(MeshInput vertex)
{
    CutoutRaster result;
    result.clip_position = project_point(vertex.coord);
    result.uv = vertex.uv;
    result.transmission = fog_transmission(result.clip_position.xyz) * lighting.rgb;
    result.fog = 0;
    return result;
}
#else
DECL_IMAGE(basemap_sampler, 0);

CrAccumOut default_ps(CutoutRaster fragment)
{
    float4 rgba = READ_IMAGE(basemap_sampler, fragment.uv);
    clip(rgba.a - 0.5);
    rgba.rgb = (rgba.rgb * fragment.transmission + fragment.fog) * g_exposure.x;
    return write_accumulation(rgba);
}
#endif
