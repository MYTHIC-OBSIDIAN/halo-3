//@generate decorator
//@stages vs ps
#include "vk_binding.hlsli"
#define FX_DECORATOR 1
#if defined(pc) && defined(VERTEX_SHADER)
FX_VK(1) cbuffer WindVS { float4 windLookup; float4 gust; };
#endif
#include "fx_platform.hlsli"

#ifdef VERTEX_SHADER
#include "atmosphere.hlsli"
#include "vertex_compression.hlsli"
#ifdef pc
FX_VK(21) cbuffer DecoratorsLightsVS { float4 lamps[80]; float4 lampCount; };
FX_VK(22) cbuffer DecoratorsVS { float4 originBias, originScale, batchSize, fadeLine, leafTransmission, wave; };
FX_VK(23) cbuffer DecoratorsGlobalsVS { float4 sunVector, sunRGB; };
#else
float4 lamps[80] : register(c16);
float4 lampCount : register(c230);
float4 originBias : register(c240);
float4 originScale : register(c241);
float4 batchSize : register(c242);
float4 windLookup : register(c243);
float4 gust : register(c244);
float4 fadeLine : register(c245);
float4 sunVector : register(c247);
float4 sunRGB : register(c248);
float4 wave : register(c249);
#endif

float3 rotate_instance(float4 q, float3 v)
{
    float3 conjugateProduct = cross(v, -q.xyz) + q.w * v;
    return (cross(q.xyz, conjugateProduct) + q.w * conjugateProduct) + dot(v, q.xyz) * q.xyz;
}

#ifdef FX_EDIT
#ifdef pc
FX_VK(24) cbuffer DecoratorsEditVS { float4 editFrame, editOrientation; };
#else
float4 editFrame : register(c17);
float4 editOrientation : register(c18);
#endif

void default_vs(float4 vertex : POSITION, float2 uv : TEXCOORD0,
                out float4 clipPos : SV_Position, out float2 coord : TEXCOORD0,
                out float3 world : TEXCOORD1)
{
    float3 p = meshScale.xyz * vertex.xyz + meshBias.xyz;
    world = rotate_instance(editOrientation, p) * editFrame.w + editFrame.xyz;
    clipPos = mul(float4(world, 1), View_Projection);
    coord = cr_xform_uv(uv, uvTransform);
}

#else

float3 local_lighting(float3 world)
{
    float3 sum = 0;
    [loop] for (int i = 0; i < lampCount.x; ++i)
    {
#ifdef pc
        int base = 5 * i;
#else
        int base = i;
#endif
        float4 bulb = lamps[base], cone = lamps[base + 1], emission = lamps[base + 2];
        float3 delta = bulb.xyz - world;
        float d2 = dot(delta, delta);
        if (d2 >= lamps[base + 4].x) continue;
        float2 attenuation = float2(1.0 / (bulb.w + d2), dot(delta * rsqrt(d2), cone.xyz));
        float4 curve = lamps[base + 3];
#ifdef pc
        attenuation = max(0.0001, attenuation * curve.xy + curve.zw);
        attenuation.y = pow(attenuation.y, emission.w) + cone.w;
        attenuation = saturate(attenuation);
#else
        attenuation = max(0, attenuation * curve.xy + curve.zw);
        attenuation.y = pow(attenuation.y, emission.w) + cone.w;
#endif
        sum += emission.rgb * (attenuation.x * attenuation.y);
    }
    return sum;
}

#ifdef FX_BEND
FX_TEX(wind_texture, 0);
float2 wind_at(float2 xy)
{
    float2 sampleAt = xy * windLookup.z + windLookup.xy;
#ifdef pc
    float4 field = LocalTexture_wind_texture.SampleLevel(LocalSampler_wind_texture, sampleAt, 0);
#else
    float4 field;
    asm { tfetch2D field, sampleAt, wind_texture, MinFilter=linear, MagFilter=linear, UseComputedLOD=false, UseRegisterGradients=false };
#endif
    return field.xy * gust.z + gust.xy;
}
#endif

void default_vs(
#ifdef pc
    float4 mesh : POSITION, float2 uv : TEXCOORD0, float3 normal : NORMAL,
    uint4 instance : TEXCOORD1, float4 orientation : TEXCOORD2, float4 ambient : TEXCOORD3,
#else
    int id : SV_VertexID,
#endif
    out float4 clipPos : SV_Position, out float4 coord : TEXCOORD0,
    out float4 lighting : TEXCOORD1, out float4 air : TEXCOORD2
#ifdef pc
    , out float3 surface : TEXCOORD3
#endif
)
{
#ifndef pc
    float instanceId = floor((id + 0.5) / batchSize.x);
    float4 instance;
    asm { vfetch instance, instanceId, position1 };
#endif
    float3 origin = instance.xyz * originScale.xyz + originBias.xyz;
    lighting.w = saturate(length(origin - FX_EYE) * fadeLine.x + fadeLine.y);
#ifndef pc
    [ifAll]
#endif
    if (lighting.w <= 0.3)
    {
        clipPos = coord = lighting = air = 0;
        return;
    }
    float kind = instance.w / 256.0;
    float sway = frac(kind);
#ifndef pc
    float4 orientation, ambient, mesh;
    float2 uv;
    float3 normal;
    float meshId = id + (floor(kind) - instanceId) * batchSize.x;
    asm {
        vfetch orientation, instanceId, normal1
        vfetch ambient, instanceId, color1
        vfetch mesh, meshId, position0
        vfetch uv.xy, meshId, texcoord0
        vfetch normal.xyz, meshId, normal0
    };
#endif
    float3 local = mesh.xyz * meshScale.xyz + meshBias.xyz;
    float2 bend = 0;
    float heightFactor = 1;
#ifdef FX_BEND
    bend = wind_at(origin.xy) * (sway * saturate(local.z));
    float height = dot(orientation, orientation) * local.z + 0.01;
    heightFactor = sqrt(height / (height + dot(bend, bend)));
#endif
#ifdef FX_WAVE
    float phase = local.z * wave.w + gust.w * wave.z + dot(origin.xy, wave.xy);
    local.x += sway * saturate(abs(local.z)) * sin(phase);
#endif
    local.z *= heightFactor;
    float3 rotated = rotate_instance(orientation, local);
    float3 world = rotated + origin;
    world.xy += bend * heightFactor;
    clipPos = mul(float4(world, 1), View_Projection);
    coord = float4(cr_xform_uv(uv, uvTransform), 0, 0);
#ifdef FX_SHADE
    float3 unitNormal = normalize(rotated);
    coord.w = length(rotated);
    coord.z = dot(rotated, sunVector.xyz) / coord.w;
#else
    float3 unitNormal = normalize(rotate_instance(orientation, normal));
#endif
    float3 extra = 0;
#ifdef FX_LAMPS
    extra = local_lighting(world);
#endif
#ifdef FX_SUN
    extra += sway * sunRGB.xyz * saturate(dot(unitNormal, sunVector.xyz));
#endif
    float3 transmission;
    fx_aerial(FX_EYE, world, transmission, air.xyz);
#ifdef SC_PORT_RETAIL
    // The instanced declaration presents this four-byte light record as D3DCOLOR.
    // The Xbox vertex fetch reads the instance stream in UBYTE4N channel order.
    ambient.rgb = ambient.bgr;
#endif
    lighting.xyz = (ambient.rgb * exp2(ambient.a * 63.75 - 31.75) + extra) * transmission;
    air.w = 0;
#ifdef pc
    air.w = clipPos.w;
    surface = unitNormal;
#endif
}
#endif
#endif

#ifdef PIXEL_SHADER
FX_TEX(diffuse_texture, 0);
#ifdef FX_EDIT
#ifndef pc
float4 cursorSphere : register(c2);
float4 cursorInk : register(c4);
#else
#define cursorSphere p_lighting_constant_1
#define cursorInk p_lighting_constant_3
#endif
CrAccumOut default_ps(FX_SCREEN, float2 uv : TEXCOORD0, float3 world : TEXCOORD1)
{
    float4 paint = FX_BIASED(diffuse_texture, uv);
    clip(paint.a - 0.3);
    float mask = step(distance(world, cursorSphere.xyz), cursorSphere.w) * cursorInk.w;
    float alpha = paint.a * p_lighting_constant_0.a * g_exposure.x;
    float3 albedo = paint.rgb * p_lighting_constant_0.rgb * g_exposure.x;
    return fx_accumulate(float4(max(lerp(albedo, cursorInk.rgb, mask), 0), alpha));
}
#else
#ifdef pc
FX_VK(25) cbuffer DecoratorsPS { float4 shadeRange; };
#else
float4 shadeRange : register(c13);
#endif
float4 default_ps(FX_SCREEN, float4 coord : TEXCOORD0, float4 illumination : TEXCOORD1,
                  float4 air : TEXCOORD2
#ifdef pc
                  , float3 surface : TEXCOORD3
#endif
) : SV_Target0
{
    float4 light = illumination;
#ifdef FX_SHADE
#ifndef pc
    [isolate]
#endif
    { light.rgb *= saturate(coord.z) * shadeRange.y + shadeRange.x; }
#endif
#ifdef pc
    air.w = 0;
#endif
    coord = FX_BIASED(diffuse_texture, coord.xy);
    float4 layer = coord * light + air;
#ifdef pc
#ifdef SC_PORT_RETAIL
    layer.a *= 0.5f / 0.3f;
#else
    clip(layer.a - 0.3f);
#endif
#else
    layer.a *= 0.5 / 0.3;
#endif
    layer.rgb *= g_exposure.x;
    return layer;
}
#endif
#endif
