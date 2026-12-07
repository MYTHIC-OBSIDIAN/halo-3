//@stages vs ps cs
//@generate s_ripple_vertex
//@entry default
//@entry active_camo
//@entry albedo
//@entry dynamic_light
//@entry shadow_apply
//@compute_entry active_camo
#include "vk_binding.hlsli"
#include "fx_platform.hlsli"

struct Ripple
{
    float2 center, drift;
    float remaining, lifetime, crestTime, amplitude;
    float2 shock;
    float radius, speed;
    float angle, angularRate, frequency, oscillatorPad;
    float firstSlice, lastSlice;
    float2 patternPad;
    float foamRadius, feather, foamTime, foamLifetime;
    float moving, oscillating, foaming, worldFoam;
    float rise, fall, animation, dissolution;
};

struct RippleVertex
{
    float4 pos : SV_Position;
    float4 samplePoint : TEXCOORD0;
    float4 wave : TEXCOORD1;
    float4 foam : TEXCOORD2;
};

struct WaterScreen
{
    float4 pos : SV_Position;
    float4 clipCoord : TEXCOORD0;
};

#if defined(COMPUTE_SHADER) || defined(VERTEX_SHADER)
#ifdef pc
FX_VK(17) cbuffer WaterRippleUpdateVS { float elapsedFrames; float3 framePad; };
#else
float elapsedFrames : register(c133);
#endif
void advance_ripple(inout Ripple r)
{
    if (r.remaining > 0)
    {
        r.radius += r.speed * elapsedFrames;
        r.angle += r.angularRate * elapsedFrames;
        if (r.moving) r.center += r.drift * elapsedFrames;
        r.remaining -= 0.03 * elapsedFrames;
        r.foamTime -= 0.03 * elapsedFrames;
    }
}
#endif

#ifdef COMPUTE_SHADER
FX_VK(20) cbuffer WaterRippleIndex { uint2 ripple_index_range; };
// The event queue and pool share the eight float4 lanes of s_water_ripple_vertex.
StructuredBuffer<Ripple> events : register(t5);
FX_VK(21) cbuffer WaterRippleAppend { float poolStart; float3 pad; float poolCapacity; };
RWStructuredBuffer<Ripple> rippleStore : register(u0);
[numthreads(64,1,1)]
void active_camo_cs(uint threadId : SV_DispatchThreadID)
{
    uint i = ripple_index_range.x + threadId;
    if (i < ripple_index_range.y && poolCapacity > 0)
        rippleStore[(i + (uint)poolStart) % (uint)poolCapacity] = events[i];
}
[numthreads(64,1,1)]
void default_cs(uint threadId : SV_DispatchThreadID)
{
    uint i = threadId + ripple_index_range.x;
    if (i < ripple_index_range.y)
    {
        Ripple r = rippleStore[i];
        advance_ripple(r);
        rippleStore[i] = r;
    }
}
#endif

#ifdef VERTEX_SHADER
#include "transition.hlsli"
#ifdef pc
StructuredBuffer<Ripple> rippleSource : register(t16);
FX_VK(16) cbuffer WaterRippleApplyVS { float4 observer, slices; };
FX_VK(18) cbuffer WaterSharedVS { float4 regionRadius, regionCenter; };
#define RIPPLE_ID uint
#else
float4 observer : register(c131);
float4 slices : register(c132);
float4 regionRadius : register(c133);
float4 regionCenter : register(c134);
float4 outputDescriptor : register(c130);
float4 drain : register(c135);
float poolStart : register(c138);
float poolCapacity : register(c139);
#define RIPPLE_ID int

Ripple load_ripple(int id)
{
    float4 location, timing, radial, osc, pattern, foam, enabled, funcs;
    asm {
        vfetch location, id, position0
        vfetch timing, id, texcoord0
        vfetch radial, id, texcoord1
        vfetch osc, id, texcoord2
        vfetch pattern, id, texcoord3
        vfetch foam, id, texcoord4
        vfetch enabled, id, color0
        vfetch funcs, id, color1
    };
    Ripple r;
    r.center=location.xy; r.drift=location.zw;
    r.remaining=timing.x; r.lifetime=timing.y; r.crestTime=timing.z; r.amplitude=timing.w;
    r.shock=radial.xy; r.radius=radial.z; r.speed=radial.w;
    r.angle=osc.x; r.angularRate=osc.y; r.frequency=osc.z;
    r.firstSlice=pattern.x; r.lastSlice=pattern.y;
    r.foamRadius=foam.x; r.feather=foam.y; r.foamTime=foam.z; r.foamLifetime=foam.w;
    r.moving=enabled.x; r.oscillating=enabled.y; r.foaming=enabled.z; r.worldFoam=enabled.w;
    r.rise=funcs.x; r.fall=funcs.y; r.animation=funcs.z; r.dissolution=funcs.w;
    return r;
}

void store_ripple(int id, Ripple r, bool spawn)
{
    const float4 stepY = float4(0,1,0,0);
    int begin = id * 8;
    int4 head = begin + int4(0,1,2,3);
    int4 tail = begin + int4(4,5,6,7);
    float4 motion = float4(r.center, r.drift);
    float4 envelope = float4(r.remaining, r.lifetime, r.crestTime, r.amplitude);
    float4 wavefront = float4(r.shock, r.radius, r.speed);
    float4 oscillator = float4(r.angle, r.angularRate, r.frequency, 0);
    float4 foam = float4(r.foamRadius, r.feather, r.foamTime, r.foamLifetime);
    asm {
        alloc export=1
        mad eA, head.x, stepY, outputDescriptor
        mov eM0, motion
        alloc export=1
        mad eA, head.y, stepY, outputDescriptor
        mov eM0, envelope
        alloc export=1
        mad eA, head.z, stepY, outputDescriptor
        mov eM0, wavefront
        alloc export=1
        mad eA, head.w, stepY, outputDescriptor
        mov eM0, oscillator
    };
    // A tick touches the foam clock. The pattern and behavior lanes are
    // immutable until the slot is recycled by the spawn pass.
    if (spawn)
    {
        float4 pattern = float4(r.firstSlice, r.lastSlice, 0, 0);
        float4 flags = float4(r.moving, r.oscillating, r.foaming, r.worldFoam);
        float4 modes = float4(r.rise, r.fall, r.animation, r.dissolution);
        asm {
            alloc export=1
            mad eA, tail.x, stepY, outputDescriptor
            mov eM0, pattern
            alloc export=1
            mad eA, tail.y, stepY, outputDescriptor
            mov eM0, foam
            alloc export=1
            mad eA, tail.z, stepY, outputDescriptor
            mov eM0, flags
            alloc export=1
            mad eA, tail.w, stepY, outputDescriptor
            mov eM0, modes
        };
    }
    else
    {
        asm {
            alloc export=1
            mad eA, tail.y, stepY, outputDescriptor
            mov eM0, foam
        };
    }
    asm {
        alloc export=1
        mad eA, drain.y, drain.yyyy, drain.yyyy
    };
    asm {
        alloc export=1
        mad eA, drain.z, drain.zzzz, drain.zzzz
    };
}

void active_camo_vs(int index : INDEX)
{
    int dest = index + poolStart;
    if (dest >= poolCapacity) dest -= poolCapacity;
    store_ripple(dest, load_ripple(index), true);
}

void default_vs(int index : INDEX)
{
    Ripple r = load_ripple(index);
    advance_ripple(r);
    store_ripple(index,r,false);
}
#endif

float2 quad_corner(RIPPLE_ID id)
{
    // Fullscreen ripple passes draw a quad list, with corners ordered around its perimeter.
    const float2 corners[4] = {float2(-1,-1),float2(1,-1),float2(1,1),float2(-1,1)};
    return corners[id];
}

RippleVertex albedo_vs(
#ifdef pc
    uint instance : SV_InstanceID, uint vertex : SV_VertexID)
#else
    int vertex : INDEX)
#endif
{
#ifdef pc
    Ripple r = rippleSource[instance / 4];
    int quadrant = instance % 4;
    // Each instanced ripple quadrant is drawn as a four-vertex triangle strip.
    int cornerIndex = vertex ^ (vertex >> 1);
#else
    int instance = (vertex + 0.5) / 16;
    Ripple r = load_ripple(instance);
    int localId = vertex - instance * 16;
    int quadrant = localId / 4;
    int cornerIndex = localId % 4;
#endif
    RippleVertex o = (RippleVertex)0;
    if (r.remaining > 0)
    {
        const float2 origins[4] = {float2(-1,-1),float2(0,-1),float2(0,0),float2(-1,0)};
        float2 corner = origins[quadrant] + (quad_corner(cornerIndex) + 1) * 0.5;
        float2 axis = length(r.shock) < 0.01 ? float2(1,0) : normalize(float3(r.shock,0)).xy;
        float2 rotated = float2(corner.x * axis.y - corner.y * axis.x, -corner.x * axis.x - corner.y * axis.y);
        float2 radial = (rotated * r.radius + r.center - observer.xy) / regionRadius.x;
        o.pos = float4(radial * rsqrt(length(radial)) + regionCenter.xy, 0, 1);
        float age = 1 - r.remaining / r.lifetime;
        float slice = lerp(r.firstSlice,r.lastSlice,transition_shape(r.animation,age));
#ifndef pc
        slice = (slice + 0.5) / slices.x;
#endif
        float h;
        if (age < r.crestTime)
            h = r.amplitude * transition_shape(r.rise,age/max(r.crestTime,0.001));
        else
            h = lerp(r.amplitude,0,transition_shape(r.fall,(age-r.crestTime)/max(1-r.crestTime,0.001)));
        o.samplePoint = float4(corner*0.5+0.5,slice,h);
        o.wave.xy = float2(r.oscillating ? abs(r.angle) : -1,r.frequency);
        if (r.foaming && r.foamTime > 0)
        {
            o.foam.x = 1-transition_shape(r.dissolution,1-r.foamTime/r.foamLifetime);
            o.foam.yz = float2(r.foamRadius,r.feather);
            if (r.worldFoam) o.foam.yz /= r.radius;
        }
    }
    return o;
}

RippleVertex dynamic_light_vs(RIPPLE_ID id : SV_VertexID)
{
    float2 c = quad_corner(id);
    RippleVertex o = (RippleVertex)0;
    o.pos = float4(c,0,1);
    o.samplePoint.xy = c*0.5+0.5;
    return o;
}

WaterScreen shadow_apply_vs(RIPPLE_ID id : SV_VertexID)
{
    WaterScreen o;
    o.pos = o.clipCoord = float4(quad_corner(id),0,1);
    return o;
}
#endif

#ifdef PIXEL_SHADER
#ifdef SC_PORT_RETAIL
#define heightFilter LocalSampler_tex_ripple_buffer_height
#define patternFilter LocalSampler_tex_ripple_pattern
#define sceneDepth tex_depth_buffer
#define sceneColor tex_ldr_buffer
#define heights tex_ripple_buffer_height
#define patterns tex_ripple_pattern
#endif
#ifdef pc
Texture2DArray<float4> patterns : register(t0);
SamplerState patternFilter : register(s0);
Texture2D<float4> heights : register(t1);
SamplerState heightFilter : register(s1);
Texture2D<float4> sceneColor : register(t0);
Texture2D<float4> sceneDepth : register(t1);
FX_VK(19) cbuffer WaterSharedPS { float4x4 unproject; float4 viewport, eye, murk, fogColor; };
#else
sampler3D patterns : register(s0);
sampler2D heights : register(s1);
sampler2D sceneColor : register(s0);
sampler2D sceneDepth : register(s1);
float4x4 unproject : register(c213);
float4 viewport : register(c218);
float4 eye : register(c219);
float4 murk : register(c220);
float4 fogColor : register(c221);
#endif
#include "simulation_pixel.hlsli"
#ifdef pc
float4 active_camo_ps(float4 xy : SV_Position) : SV_Target0 { return default_ps(xy); }
#else
float4 active_camo_ps(float2 xy : VPOS) : COLOR0 { return default_ps(xy); }
#endif

float4 albedo_ps(RippleVertex v) : SV_Target0
{
    float3 uvw = v.samplePoint.xyz;
    float4 stamp;
#ifdef pc
    uint w,h,n;
    patterns.GetDimensions(w,h,n);
    float layer = frac(uvw.z)*n;
    float next = layer >= n-1 ? 0 : layer+1;
    stamp = lerp(patterns.Sample(patternFilter,float3(uvw.xy,layer)),
                 patterns.Sample(patternFilter,float3(uvw.xy,next)),frac(layer));
#else
    asm { tfetch3D stamp, uvw, patterns, MagFilter=linear, MinFilter=linear, MipFilter=linear, VolMagFilter=linear, VolMinFilter=linear };
#endif
    float height = (stamp.r-0.5) * v.samplePoint.w;
    [branch] if (v.wave.x > -0.01)
    {
        float phase = v.wave.x - length(uvw.xy * 2 - 1) * v.wave.y;
        height *= cos(phase);
    }
    float foam = 0;
    [branch] if (v.foam.x > 0.01)
    {
        float inside = max(v.foam.y - length(uvw.xy * 2 - 1), 0);
        foam = min(inside / max(v.foam.z, 0.001), 1) * v.foam.x * stamp.a;
    }
    return float4(height,foam,0,0);
}

float4 dynamic_light_ps(RippleVertex v) : SV_Target0
{
    float4 uv = v.samplePoint;
    float4 center, east, north;
#ifdef pc
    uint w,h;
    heights.GetDimensions(w,h);
    center = heights.Sample(heightFilter,uv.xy);
    east = heights.Sample(heightFilter,uv.xy + float2(1.0/w,0));
    north = heights.Sample(heightFilter,uv.xy + float2(0,1.0/h));
#else
    asm { tfetch2D center, uv, heights, MagFilter=point, MinFilter=point };
    asm { tfetch2D east, uv, heights, MagFilter=point, MinFilter=point, OffsetX=1.0 };
    asm { tfetch2D north, uv, heights, MagFilter=point, MinFilter=point, OffsetY=1.0 };
#endif
    float2 gradient = float2(east.r, north.r) - center.r;
    float3 channels = float3(saturate((center.r + 1) * 0.5), saturate(gradient * 0.5 + 0.5));
    float2 border = saturate(100*(0.497-abs(uv.xy-0.5)));
    float coverage = min(border.x, border.y);
    return float4(lerp(0.5, channels, coverage), center.g * coverage);
}

CrAccumOut shadow_apply_ps(WaterScreen v)
{
    float2 ndc = v.clipCoord.xy / v.clipCoord.w;
#ifdef pc
    int3 pixel = int3(v.pos.xy,0);
    float z = sceneDepth.Load(pixel).r;
    float3 rgb = sceneColor.Load(pixel).rgb;
#else
    float2 uv = ndc*0.5+0.5;
    uv.y = 1-uv.y;
    uv = viewport.xy + uv*viewport.zw;
    float z = tex2D(sceneDepth,uv).r;
    float3 rgb = tex2D(sceneColor,uv).rgb;
#endif
    float4 world = mul(float4(ndc,z,1),unproject);
    float distanceToEye = length(eye.xyz - world.xyz/world.w);
    float opacity = 1-saturate(1/exp(murk.x*distanceToEye));
    return cr_encode_accum_mrt(float4(lerp(fogColor.rgb,rgb,0.5*saturate(1-opacity)),1));
}
#endif
