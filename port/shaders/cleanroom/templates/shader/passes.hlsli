#ifndef CR_LIGHTING_PASSES
#define CR_LIGHTING_PASSES
#define CR_JOIN_INNER(a,b) a##b
#define CR_JOIN(a,b) CR_JOIN_INNER(a,b)
#define CR_PASS CR_JOIN(CR_EP_,entry_point)
#define CR_EP_albedo 1
#define CR_EP_static_default 2
#define CR_EP_static_per_pixel 3
#define CR_EP_static_per_vertex 4
#define CR_EP_static_sh 5
#define CR_EP_static_prt_ambient 6
#define CR_EP_static_prt_linear 7
#define CR_EP_static_prt_quadratic 8
#define CR_EP_dynamic_light 9
#define CR_EP_shadow_generate 10
#define CR_EP_shadow_apply 11
#define CR_EP_active_camo 12
#define CR_EP_lightmap_debug_mode 13
#define CR_EP_static_per_vertex_color 14
#define CR_EP_dynamic_light_cinematic 17
#if CR_PASS == 0 && !defined(CR_DECAL_VERTEX)
#error Select a shader lighting entry_point
#endif
#if defined(pc)
#ifdef __spirv__
#define CR_BUFFER(slot) [[vk::binding(slot,0)]]
#else
#define CR_BUFFER(slot)
#endif
#define CR_UVZ float3
#define CR_CLIP float clipDistance : SV_ClipDistance;
#define CR_SET_CLIP(o) o.clipDistance = dot(o.position,v_clip_plane)
#define CR_POSITION SV_Position
#else
#define CR_UVZ float2
#define CR_CLIP
#define CR_SET_CLIP(o)
#if defined(PIXEL_SHADER) && defined(PS_VPOS)
#define CR_POSITION VPOS
#else
#define CR_POSITION POSITION0
#endif
#endif
#endif
