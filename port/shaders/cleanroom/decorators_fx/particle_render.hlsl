//@generate s_particle_vertex
#include "vk_binding.hlsli"
#include "effect_render.hlsli"
struct ParticleVertex
{
    float4 pos : SV_Position;
    float4 tint : COLOR0;
    float4 fogDepth : COLOR1;
    float4 atlas : TEXCOORD0;
    float4 blend : TEXCOORD1;
    float4 normal : TEXCOORD2;
};

#ifdef VERTEX_SHADER
#ifdef pc
#include "packed_state.hlsli"
StructuredBuffer<ParticleRecord> particles : register(t16);
#ifdef FX_TEMPLATE_PARTICLE
FX_VK(4) cbuffer ParticleProbeVS { float4 v_lighting_constant_0; };
cbuffer ParticleEmitterVS : register(b10)
{
    float4 g_render_state[10], g_motion_blur_state[3], g_all_sprite_frames[16];
    float4 g_sprite, hidden_from_compiler, local_to_world[4];
    float4 starting_uv_scale, ending_uv_scale, self_illum_color;
    float4 category_lighting, category_frame_blend, category_specialized_rendering, category_fog, category_blend_mode, category_self_illumination;
};
FX_VK(20) cbuffer ParticleIndex { uint2 particle_index_range; };
#define rectangle g_sprite
#define range particle_index_range
#define settings g_render_state
#define discardPosition hidden_from_compiler
#define frameCounts g_all_sprite_frames[0]
#define observerVelocity g_motion_blur_state[0]
#define observerRotation g_motion_blur_state[1]
#define stretch g_motion_blur_state[2]
// The game uploads forward, left, up and position separately at c33..c36.
#define localFrame transpose(float4x3(local_to_world[0].xyz, local_to_world[1].xyz, local_to_world[2].xyz, local_to_world[3].xyz))
#define FX_FMT_s_particle_model_vertex 1
#define FX_FMT_s_particle_vertex 0
#define FX_FMT_I(t) FX_FMT_##t
#define FX_FMT(t) FX_FMT_I(t)
#define FX_MODEL FX_FMT(vertex_type)
#if FX_MODEL
cbuffer ParticleMeshVS : register(b14)
{
    float4 position_compression_scale, position_compression_offset, uv_compression_scale_offset;
    float4 g_all_mesh_variants[16];
};
struct ParticleMeshVertex { float4 position, uv, normal; };
StructuredBuffer<ParticleMeshVertex> mesh_vertices : register(t17);
#endif
#else
FX_VK(4) cbuffer LightingVS { float4 vertexLight[10]; };
cbuffer MaterialParameters : register(b10) { float4 startUV, endUV, emission; };
FX_VK(20) cbuffer ParticleIndex { uint2 range; };
FX_VK(21) cbuffer ParticleRenderVS
{
    float4 discardPosition;
    float3x4 localFrame;
    float localPad;
    float4 observerVelocity, observerRotation, stretch, rectangle;
    float4 settings[10];
    float4 frameCounts, atlasRects[15];
    bool collide;
};
#endif
#else
#include "vertex_compression.hlsli"
#include "pool_fetch.hlsli"
float4 discardPosition : register(c32);
float3x4 localFrame : register(c33);
float4 emission : register(c56);
float4 observerVelocity : register(c57);
float4 observerRotation : register(c58);
float4 stretch : register(c59);
float4 rectangle : register(c60);
float4 settings[10] : register(c61);
float4 vertexLight[10] : register(c240);
float2 meshCounts : register(c16);
float2 frameCounts : register(c40);
float4 meshRanges[15] : register(c17);
float4 atlasRects[15] : register(c41);
#endif

float3 safe_up(float3 v) { return abs(v.z)<0.99 ? float3(0,0,1) : float3(1,0,0); }

float3x3 billboard(float3 center, float3 velocity)
{
    int mode = settings[7].x;
    float3 a=float3(1,0,0), b=float3(0,1,0);
    float3 sight = center-FX_EYE;
    if (mode == 0) { a = -CAMERA_LEFT; b = CAMERA_UP; }
    else if (mode == 1)
    {
        float3 dir = normalize(sight);
        a = normalize(cross(dir,safe_up(dir)));
        b = normalize(cross(a,dir));
    }
    else if (mode == 2 || mode == 4 || mode == 6)
    {
        a = mode == 2 ? normalize(velocity) : (mode == 4 ? float3(0,0,1) : localFrame._m02_m12_m22);
        b = normalize(cross(a,sight));
    }
    else if (mode == 3)
    {
        float3 dir = normalize(velocity);
        a = normalize(cross(dir,safe_up(dir)));
        b = cross(dir,a);
    }
    else if (mode == 7)
    {
        a = localFrame._m00_m10_m20; b = localFrame._m01_m11_m21;
    }
    else if (mode != 5 && mode != 8)
    {
        a = normalize(velocity);
        b = normalize(cross(abs(a.x)<0.99 ? float3(1,0,0) : float3(0,0,1),a));
    }
    return float3x3(a,b,cross(a,b));
}

float3x3 axis_rotation(float3 a,float angle)
{
    float s,c;
    sincos(angle,s,c);
    float3 d = (1-c)*a;
    return float3x3(d*a.x + float3(c,s*a.z,-s*a.y),
                    d*a.y + float3(-s*a.z,c,s*a.x),
                    d*a.z + float3(s*a.y,-s*a.x,c));
}

int frame_index(float phase, int count, bool reverse)
{
    if (count == 1) return 0;
    int span = count - (FX_FLAG(settings[2].x,0) ? 1 : 0);
    float f = phase * span;
    if (reverse) f = span-f;
    return floor(fmod(f,(float)count));
}

ParticleVertex default_vs(
#ifdef pc
    uint instance : SV_InstanceID, uint vertex : SV_VertexID)
#else
    int raw : INDEX)
#endif
{
#ifdef pc
    #if FX_MODEL
    int raw = vertex + range.x;
#else
    int raw = instance*4 + (vertex ^ ((vertex & 2)>>1)) + range.x;
#endif
#endif
    int id = round((raw+0.5)/settings[8].x-0.5);
    int corner = raw-id*settings[8].x;
#ifdef pc
    ParticleRecord r = particles[id];
    float4 centerSize=r.centerSize, velocity=half_quad(r.velocity), time=half_quad(r.clocks);
    float4 paint=unpack_color(r.color), birth=unpack_color(r.birthColor);
    float4 seeds=unit_quad(r.seedsA), rotations=unit_quad(r.rotations);
    float black=unit_pair(r.palette).x;
    #if FX_MODEL
    const bool model = true;
#else
    const bool model = false;
#endif
#else
    float4 fields[11];
    fetch_fields(id,fields);
    float4 centerSize=fields[0], velocity=fields[1], time=fields[5], paint=fields[9], birth=fields[10];
    float4 seeds=fields[2], rotations=fields[4];
    float black=fields[7].x;
    bool model=discardPosition.y!=0;
#endif
    ParticleVertex o = (ParticleVertex)0;
    [branch] if (time.z >= 1 || paint.a == 0)
    {
        o.pos = discardPosition.x;
    }
    else
    {
        float flags = settings[1].x;
        bool reverse = FX_FLAG(settings[2].x,1) && FX_FLAG(256*seeds.z,0);
        float animation = rotations.z+rotations.w;
        float angle = 6.28318530718*(rotations.x+rotations.y+(FX_FLAG(flags,5)?0.25:0));
        float2 uv;
        float3 coords, meshNormal;
        float3x3 rotation;
#if FX_MODEL
        {
            float2 limits = g_all_mesh_variants[1 + frame_index(animation, int(g_all_mesh_variants[0].x), reverse)].xy;
            ParticleMeshVertex v = mesh_vertices[int(limits.x) + min(corner, int(limits.y - limits.x))];
            coords = v.position.xyz * position_compression_scale.xyz + position_compression_offset.xyz;
            uv = v.uv.xy * uv_compression_scale_offset.xy + uv_compression_scale_offset.zw;
            meshNormal = v.normal.xyz;
            rotation = axis_rotation(unpack_axis(r.axis), angle);
        }
        if (!model)
#elif !defined(pc)
        if (model)
        {
            float2 limits = meshRanges[frame_index(animation,meshCounts.x,reverse)].xy;
            int k = min(corner,limits.y-limits.x)+limits.x;
            float4 modelPoint, modelUV, modelAxis;
            asm {
                vfetch modelPoint, k, position0
                vfetch modelUV, k, texcoord0
                vfetch modelAxis, k, normal0
            };
            coords = modelPoint.xyz*meshScale.xyz+meshBias.xyz;
            uv = cr_xform_uv(modelUV.xy,uvTransform);
            meshNormal = modelAxis.xyz;
            rotation = axis_rotation(fields[8].xyz,angle);
        }
        else
#endif
        {
            const float2 corners[4]={float2(0,0),float2(1,0),float2(1,1),float2(0,1)};
            uv = corners[corner];
            coords = float3(uv*rectangle.zw+rectangle.xy,0);
            meshNormal = float3(0,0,1);
            float s,c;
            sincos(angle,s,c);
            rotation = float3x3(c,s,0,-s,c,0,0,0,1);
        }
        float3 world = mul(localFrame,float4(centerSize.xyz,1));
        float3 motion = mul((float3x3)localFrame,velocity.xyz);
        float aspect = velocity.w;
        if (FX_FLAG(flags,8))
        {
            float3 sight=world-FX_EYE;
            motion -= observerVelocity.xyz;
            motion -= cross(sight,observerRotation.xyz)/dot(sight,sight);
            aspect += length(motion)*stretch.x/(30*centerSize.w);
        }
        coords.x *= aspect;
        float3x3 basis=mul(rotation,billboard(world,motion));
        float3 normalAxis=cross(basis[0],basis[1]);
        float curve=tan(settings[4].x*1.57079632679);
        if (curve>0)
            normalAxis += normalize(curve*mul(coords.xy/(length(coords.xy)+0.0001),float2x3(basis[0],basis[1])));
        o.normal.xyz=mul(meshNormal,float3x3(basis[0],basis[1],normalAxis));
        world += mul(coords,basis)*centerSize.w;
        o.pos=mul(float4(world,1),View_Projection);
        float depth=dot(CAMERA_FORWARD,world-FX_EYE);
        o.fogDepth.w=depth;
        if (FX_FLAG(flags,0) && FX_FLAG(256*seeds.x,0)) uv.x=1-uv.x;
        if (FX_FLAG(flags,1) && FX_FLAG(256*seeds.y,0)) uv.y=1-uv.y;
        o.blend=float4(0,saturate(black),uv);
        #ifdef FX_TEMPLATE_PARTICLE
        int frame = frame_index(animation, int(frameCounts.x), reverse);
        float4 rect = g_all_sprite_frames[1 + frame];
        if (category_frame_blend.x != 0)
        {
            float phase = animation * (frameCounts.x - (FX_FLAG(settings[2].x,0) ? 1 : 0));
            o.blend.x = frameCounts.x == 1 ? 0 : frac(reverse ? -phase : phase);
            float4 nextRect = g_all_sprite_frames[1 + (frame + 1) % max(1, int(frameCounts.x))];
            // The overlapping sprites use opposite halves of the same scalar zoom curve.
            float2 centered = uv - 0.5;
            float halfPhase = 0.5 * o.blend.x;
            float2 nextUV = centered / lerp(starting_uv_scale.x, ending_uv_scale.x, halfPhase) + 0.5;
            uv = centered / lerp(starting_uv_scale.x, ending_uv_scale.x, halfPhase + 0.5) + 0.5;
            o.atlas.zw = nextUV * nextRect.zw + settings[5].xy * settings[6].x * abs(nextRect.zw) + nextRect.xy;
        }
        o.normal.w = unit_pair(r.palette).y;
#else
        float4 rect=atlasRects[frame_index(animation,frameCounts.x,reverse)];
#endif
        o.atlas.xy=uv*rect.zw + settings[5].xy*settings[6].x*abs(rect.zw)+rect.xy;
        float3 transmission,haze;
#ifdef FX_TEMPLATE_PARTICLE
        transmission = 1; haze = 0;
        if (category_fog.x != 0) fx_aerial(FX_EYE,world,transmission,haze);
        o.fogDepth.rgb = category_self_illumination.x != 0 ? self_illum_color.rgb * luminousExposure.y : 0;
        o.fogDepth.rgb += haze * fxExposure.x;
#else
        fx_aerial(FX_EYE,world,transmission,haze);
        o.fogDepth.rgb=emission.rgb*luminousExposure.y + haze*fxExposure.x;
#endif
        o.tint.rgb=paint.rgb*birth.rgb*time.w*exp2(birth.w);
        o.tint.rgb *= transmission;
#ifdef FX_TEMPLATE_PARTICLE
        if (category_blend_mode.x != 2)
            o.tint.rgb *= (category_blend_mode.x == 1 || category_blend_mode.x == 8) ? luminousExposure.y : fxExposure.x;
        if (category_lighting.x == 2) o.tint.rgb *= v_lighting_constant_0.rgb * 0.2820948;
        if (category_specialized_rendering.x != 0)
        {
            o.fogDepth.xy = float2(dot(basis[0], -CAMERA_LEFT), dot(basis[1], -CAMERA_LEFT));
            o.normal.xy = float2(dot(basis[0], CAMERA_UP), dot(basis[1], CAMERA_UP));
        }
#else
        o.tint.rgb *= (0.886227*vertexLight[0].rgb)/3.1415926535;
#endif
        o.tint.a=paint.a;
        if (FX_FLAG(flags,6)) o.tint.a*=time.w;
        if (!settings[3].x) o.tint.a*=saturate(settings[9].x*(depth-settings[9].y));
        if (FX_FLAG(flags,7))
        {
            float theta=1.57079632679-acos(abs(dot(normalize(world-FX_EYE),o.normal.xyz)));
            o.tint.a*=saturate(settings[9].z*(theta-settings[9].w));
        }
        if (o.tint.a == 0 && !model) o.pos=discardPosition.x;
    }
    return o;
}
#endif

#ifdef PIXEL_SHADER
#ifndef pc
float4 p_lighting_constant_2 : register(c3);
float4 p_lighting_constant_3 : register(c4);
float4 p_lighting_constant_4 : register(c5);
float4 p_lighting_constant_5 : register(c6);
float4 p_lighting_constant_6 : register(c7);
float4 p_lighting_constant_7 : register(c8);
float4 p_lighting_constant_8 : register(c9);
float4 p_lighting_constant_9 : register(c10);
#endif
float3 particle_irradiance(float3 n,float alpha)
{
    float3 first=float3(dot(n,p_lighting_constant_1.xyz),dot(n,p_lighting_constant_2.xyz),dot(n,p_lighting_constant_3.xyz));
    float3 products=n*n.yzx;
    float3 mixed=float3(dot(products,p_lighting_constant_4.xyz),dot(products,p_lighting_constant_5.xyz),dot(products,p_lighting_constant_6.xyz));
    float4 squares=float4(n*n,1.0/3.0);
    float3 second=float3(dot(squares,p_lighting_constant_7),dot(squares,p_lighting_constant_8),dot(squares,p_lighting_constant_9));
    float3 ambient=0.886227*p_lighting_constant_0.rgb;
    float3 full=ambient-1.023328*first-0.858086*mixed-0.429043*second;
    return lerp(ambient/3.1415926535,full/3.1415926535,alpha);
}

#ifdef pc
float4 default_ps(ParticleVertex v) : SV_Target0
#else
CrAccumOut default_ps(ParticleVertex v)
#endif
{
    float4 layer=lerp(FX_BIASED(base_map,v.atlas.xy),FX_BIASED(base_map,v.atlas.zw),v.blend.x);
    layer.a=threshold_alpha(v.blend.y,layer.a);
    layer*=v.tint;
    layer.rgb*=particle_irradiance(normalize(v.normal.xyz),layer.a);
    layer.rgb=lerp(1,layer.rgb,layer.a);
#ifdef pc
    float4 target=float4(layer.rgb,layer.a*g_exposure.w);
    if (LDR_gamma2) target.rgb=fx_sqrt(target.rgb);
    return target;
#else
    return fx_accumulate(layer);
#endif
}
#endif
