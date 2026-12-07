// DXC allocates live cbuffers densely in DXIL. Vulkan uses the full ABI slot map.
#ifdef __spirv__
#define WT_BUFFER(slot) : register(slot)
#else
#define WT_BUFFER(slot)
#endif

#define WT_DIGIT(place) (WT_VARIANT / (place) - 10 * (WT_VARIANT / ((place)*10)))
#define WT_JOIN_RAW(a,b) a##b
#define WT_JOIN(a,b) WT_JOIN_RAW(a,b)
#define WT_ID_albedo 1
#define WT_ID_static_per_pixel 3
#define WT_ID_static_per_vertex 4
#define WT_ID_static_sh 5
#define WT_ID_static_prt_ambient 6
#define WT_ID_static_prt_linear 7
#define WT_ID_static_prt_quadratic 8
#define WT_ID_dynamic_light 9
#define WT_ID_lightmap_debug_mode 13
#define WT_ID_water_tessellation 15
#define WT_ID_dynamic_light_cinematic 17
#define WT_PASS WT_JOIN(WT_ID_,entry_point)

#ifdef pc
#if WT_PASS == 13
#define WT_RT0 SV_Target
#else
#define WT_RT0 SV_Target0
#endif
#define WT_RT1 SV_Target1
#define WT_POSITION float4 screen : SV_Position;
#else
#define WT_RT0 COLOR0
#define WT_RT1 COLOR1
#define WT_POSITION float2 screen : VPOS;
#endif
struct ColorPair
{
    float4 primary : WT_RT0;
    float4 secondary : WT_RT1;
};
