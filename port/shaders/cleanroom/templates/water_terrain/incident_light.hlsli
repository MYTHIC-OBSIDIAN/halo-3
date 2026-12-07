struct Incident
{
    float3 direction;
    float3 energy;
};

Incident sample_light(int i, float4 source, float3 ray, float radius2)
{
    float4 cone = WT_LIGHT(i,1);
    float4 lamp = WT_LIGHT(i,2);
    float4 attenuation = WT_LIGHT(i,3);
    Incident result;
    result.direction = ray * rsqrt(radius2);
    float2 profile = float2(1.0 / (source.w + radius2), dot(result.direction, cone.xyz));
    profile = profile * attenuation.xy + attenuation.zw;
#ifdef pc
    profile = max(.0001, profile);
    float strength = saturate(profile.x) * saturate(pow(profile.y, lamp.w) + cone.w);
#else
    profile = max(0, profile);
    float strength = profile.x * (pow(profile.y, lamp.w) + cone.w);
#endif
    result.energy = lamp.rgb * strength;
    return result;
}

void local_lighting(float3 point_ws, float3 normal_ws, float3 mirror_ws, float gloss,
                    out float3 diffuse, out float3 specular)
{
    diffuse = 0;
    specular = 0;
    [loop] for (int i = 0; i < simple_light_count; ++i)
    {
        float4 source = WT_LIGHT(i,0);
        float3 delta = source.xyz - point_ws;
        float radius2 = dot(delta, delta);
        if (radius2 >= WT_LIGHT(i,4).x)
            continue;
        Incident l = sample_light(i, source, delta, radius2);
        diffuse += l.energy * max(0.05, dot(normal_ws, l.direction));
        float highlight = pow(max(0, dot(mirror_ws, l.direction)), gloss);
#ifdef pc
        if (gloss == 0) highlight = 1;
#endif
        specular += l.energy * highlight;
    }
    specular *= gloss;
}

#ifdef pc
#define WT_SLICE(name,uv,slice) GlobalTexture_##name.Sample(GlobalSampler_##name,float3(uv,slice))
#else
float4 sample_layer(sampler3D volume, float2 uv, float depth_offset)
{
    float4 value;
    float3 origin = float3(uv, 0);
    asm { tfetch3D value, origin, volume, OffsetZ = depth_offset };
    return value;
}
#define WT_SLICE(name,uv,slice) sample_layer(GlobalTexture_##name,uv,(slice)+0.5)
#endif

float3 unpack_probe_pair(float4 lo, float4 hi, float scale)
{
    return ((lo.rgb + hi.rgb) * 2 - 2) * (lo.a * hi.a * scale);
}

#define WT_PROBE_PAIR(name,uv,layer,scale) \
    unpack_probe_pair(WT_SLICE(name,uv,layer), WT_SLICE(name,uv,(layer)+1), scale)
