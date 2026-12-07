#if WT_PRT
#include "../shader/hlsl_vertex_types.hlsli"
#else
struct LitFragment
{
    WT_POSITION
#ifdef pc
#if WT_DYNAMIC
    float4 clip0 : SV_ClipDistance0;
    float2 clip1 : SV_ClipDistance1;
#else
    float clip_plane : SV_ClipDistance;
#endif
#endif
#if WT_PASS == 4
    float4 texcoord : TEXCOORD0;
#else
    float2 texcoord : TEXCOORD0;
#endif
    float3 n : TEXCOORD1;
    float3 b : TEXCOORD2;
    float3 t : TEXCOORD3;
#if WT_PASS == 3
    float4 atlas : TEXCOORD4_centroid;
    float3 to_eye : TEXCOORD5;
#else
    float3 to_eye : TEXCOORD4;
#endif
#if WT_DYNAMIC
    float4 projector : TEXCOORD5;
#endif
#if WT_PASS == 4
    float4 red : TEXCOORD5;
    float4 green : TEXCOORD6;
    float4 blue : TEXCOORD7;
    float3 sun : TEXCOORD8;
    float4 extinction : COLOR0;
#else
    float3 extinction : COLOR0;
    float3 fog : COLOR1;
#endif
};
#endif

float3 specular_light(Incident l, float3 normal_ws, float3 mirror_ws, float nv, float gloss)
{
    if (dot(l.direction, normal_ws) > 0 && nv > 0)
    {
        float cosine = max(dot(l.direction, mirror_ws), 0);
        return l.energy * (pow(cosine, gloss) * ((gloss + 1) / 6.2832));
    }
    return 0;
}

float3 gloss_color(Surface s, float3 base, float nv)
{
    float3 facing = lerp(s.tint.rgb, base, s.tint.a);
    return lerp(facing, 1, pow(1 - saturate(nv), s.fresnel));
}

#if WT_DYNAMIC
#include "terrain_shadow.hlsli"
#if WT_PASS == 9
#define WT_LIGHT_ENTRY dynamic_light_ps
#else
#define WT_LIGHT_ENTRY dynamic_light_cine_ps
#endif

ColorPair WT_LIGHT_ENTRY(LitFragment f)
{
    Surface s = read_surface(f.texcoord);
    float3 normal_ws = WT_GBUFFER(normal_texture,f.screen.xy).xyz * 2 - 1;
    float3 eye = normalize(f.to_eye);
    float3 point_ws = Camera_Position_PS - f.to_eye;
    float4 source = WT_LIGHT(0,0);
    float3 delta = source.xyz - point_ws;
    Incident l = sample_light(0, source, delta, dot(delta, delta));
    float3 projected = f.projector.xyz / f.projector.w;
    l.energy *= WT_SAMPLE(dynamic_light_gel_texture, material_uv(projected.xy,p_lighting_constant_4)).rgb;
    float3 lit = 0;
    if (dot(l.energy,l.energy) > 1e-7)
    {
        float4 paint = WT_GBUFFER(albedo_texture,f.screen.xy);
        lit = l.energy * dot(l.direction, normal_ws) * paint.rgb * s.diffuse;
#if WT_GLOSSY
        float nv = dot(normal_ws, eye);
        float3 mirror_ws = normalize((nv * normal_ws - eye) * 2 + eye);
        float3 highlight = specular_light(l,normal_ws,mirror_ws,nv,s.gloss);
        lit += paint.a * gloss_color(s,paint.rgb,nv) * highlight * s.direct;
#endif
        lit *= visibility(projected);
    }
    return store_radiance(float4(lit * f.extinction * g_exposure.x, 1));
}

#else
struct Probe
{
    float3 constant_term;
    float3x3 first_order;
    Incident sun;
};

#if WT_PRT
Probe read_probe(CrLightingVaryings f)
#else
Probe read_probe(LitFragment f)
#endif
{
    Probe p;
#if WT_PASS == 5 || WT_PRT
    p.constant_term = p_lighting_constant_0.rgb;
    p.first_order = float3x3(p_lighting_constant_1.rgb, p_lighting_constant_2.rgb, p_lighting_constant_3.rgb);
    p.sun.direction = k_ps_dominant_light_direction.xyz;
    p.sun.energy = k_ps_dominant_light_intensity.rgb;
#else
#if WT_PASS == 3
    float3 scales = p_lightmap_compress_constant_0.xyz;
    p.constant_term = WT_PROBE_PAIR(lightprobe_texture_array,f.atlas.xy,0,scales.x);
    float3 y = WT_PROBE_PAIR(lightprobe_texture_array,f.atlas.xy,2,scales.y);
    float3 z = WT_PROBE_PAIR(lightprobe_texture_array,f.atlas.xy,4,scales.z);
    float3 x = WT_PROBE_PAIR(lightprobe_texture_array,f.atlas.xy,6,p_lightmap_compress_constant_1.x);
    p.first_order = transpose(float3x3(x, y, -z));
    p.sun.energy = WT_PROBE_PAIR(dominant_light_intensity_map,f.atlas.xy,0,p_lightmap_compress_constant_1.y);
#else
    p.constant_term = float3(f.red.x, f.green.x, f.blue.x);
    p.first_order = float3x3(f.red.wyz * float3(1,1,-1), f.green.wyz * float3(1,1,-1),
                             f.blue.wyz * float3(1,1,-1));
    p.sun.energy = f.sun;
#endif
#if WT_PASS == 3
    float3 direction = -p.first_order[0]*.212656 - p.first_order[1]*.715158 - p.first_order[2]*.0721856;
#else
    float3 direction = (f.red.wyz*.212656 + f.green.wyz*.715158 + f.blue.wyz*.0721856) * float3(-1,-1,1);
#endif
#if WT_PASS == 3 && defined(pc)
    float norm2 = dot(direction, direction);
    p.sun.direction = norm2 > 0 ? direction * rsqrt(norm2) : 0;
#else
    p.sun.direction = normalize(direction);
#endif
#endif
    return p;
}

float3 irradiance(Probe p, float3 n, bool diffuse)
{
#if WT_PASS == 3 || WT_PASS == 4
    if (diffuse)
    {
        float3 basis = -.4886025 * p.sun.direction;
        p.first_order[0] -= basis * p.sun.energy.r;
        p.first_order[1] -= basis * p.sun.energy.g;
        p.first_order[2] -= basis * p.sun.energy.b;
        p.constant_term -= .2820948 * p.sun.energy;
    }
#endif
    float3 value = .886227*p.constant_term + (-1.023328)*mul(p.first_order,n);
#if WT_PASS == 5 || WT_PRT
    float3 mixed = n * n.yzx;
    float4 square = float4(n*n, 1.0/3.0);
    float3x3 cross_terms = float3x3(p_lighting_constant_4.rgb,p_lighting_constant_5.rgb,p_lighting_constant_6.rgb);
    float3x4 diagonal = float3x4(p_lighting_constant_7,p_lighting_constant_8,p_lighting_constant_9);
    value += (-.858086)*mul(cross_terms,mixed);
    value -= .429043*mul(diagonal,square);
#endif
    value /= 3.1415926535;
#if WT_PASS == 3 || WT_PASS == 4
    if (diffuse)
        value += max(dot(p.sun.direction,n),0) * p.sun.energy * .281;
#endif
    return value;
}

#if WT_GLOSSY && WT_ENV
float3 reflected_environment(float3 ray, float3 indirect, float gloss)
{
    ray.y = -ray.y;
    float floorLod = 0;
#ifdef pc
    float3 direction = normalize(ray);
    float footprint = max(length(ddx(direction)), length(ddy(direction)));
    floorLod = 6 * sqrt(footprint) - 0.6f;
#endif
#if WT_ENV == 1
#ifdef SC_PORT_RETAIL
    float4 sky = WT_CUBE_LOD(environment_map, ray, max(0, floorLod));
#else
    float4 sky = WT_CUBE_LOD(environment_map, ray, 0);
#endif
    return sky.rgb * indirect * MP_env_tint_color.rgb * sky.a;
#else
    float rough = max(.01, 1.01 - gloss / 200);
    float mip = max(floorLod, rough * MP_env_roughness_scale.x * 4);
    float4 a = WT_CUBE_LOD(dynamic_environment_map_0, ray, mip);
    float4 b = WT_CUBE_LOD(dynamic_environment_map_1, ray, mip);
    float3 t = dynamic_environment_blend.rgb;
    return ((a.rgb * a.a * 256)*t + (b.rgb * b.a * 256)*(1-t)) * MP_env_tint_color.rgb * indirect;
#endif
}
#endif

#if WT_PRT
ColorPair static_prt_ps(CrLightingVaryings f)
#else
ColorPair WT_JOIN(entry_point,_ps)(LitFragment f)
#endif
{
    Probe probe = read_probe(f);
#if WT_PRT
    Surface s = read_surface(f.uv.xy);
    float2 screen = f.position.xy;
    float3 to_eye = f.toEye;
    float3 extinction = f.trans;
    float3 scatter = f.haze;
    float4 transfer = f.transfer;
#else
    Surface s = read_surface(f.texcoord.xy);
    float2 screen = f.screen.xy;
    float3 to_eye = f.to_eye;
    float3 extinction = f.extinction.rgb;
#if WT_PASS == 4
    float3 scatter = float3(f.texcoord.zw,f.extinction.w);
#else
    float3 scatter = f.fog;
#endif
    float4 transfer = 1;
#endif
    float3 n = WT_GBUFFER(normal_texture,screen).xyz * 2 - 1;
    float3 eye = normalize(to_eye);
    float3 mirror_ws = -normalize(reflect(eye,n));
    float3 diffuse, specular;
    local_lighting(Camera_Position_PS-to_eye,n,mirror_ws,s.gloss,diffuse,specular);
    float4 paint = WT_GBUFFER(albedo_texture,screen);
    float3 lit = paint.rgb * (irradiance(probe,n,true) * transfer.x + diffuse) * s.diffuse;
#if WT_GLOSSY
    float nv = dot(n,eye);
    float3 sky = max(0,irradiance(probe,mirror_ws,false)) * transfer.z;
    float3 env = 0;
#if WT_ENV
    env = reflected_environment(mirror_ws,sky,s.gloss) * s.reflection;
#endif
    float3 sun = specular_light(probe.sun,n,mirror_ws,nv,s.gloss) * transfer.w;
    lit += paint.a * gloss_color(s,paint.rgb,nv) * (env + sky*s.ambient + (specular+sun)*s.direct);
#endif
    return store_radiance(float4((lit*extinction + scatter)*g_exposure.x, 1));
}
#endif
