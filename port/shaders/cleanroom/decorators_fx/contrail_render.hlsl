//@generate s_contrail_vertex
#include "vk_binding.hlsli"
#define FX_TRAIL_DRAW 1
#ifdef pc
#ifdef FX_TEMPLATE_TRAIL
// Global render methods bind these arrays through the glvs constant table.
// The explicit preview shader uses its own Xbox register assignments.
#define rows g_strip
#define stripState g_all_state
cbuffer TrailCategories : register(b10)
{
    float category_blend_mode : packoffset(c0);
    float category_fog : packoffset(c1);
};
#endif
FX_VK(1) cbuffer ContrailStrip { float rows[8]; };
#endif
#include "effect_render.hlsli"

struct TrailVertex
{
    float4 pos : SV_Position;
    float4 tint : COLOR0;
    float4 haze : COLOR1;
    float4 pattern : TEXCOORD0;
};

#ifdef VERTEX_SHADER
#ifdef pc
#include "packed_state.hlsli"
StructuredBuffer<TrailRecord> vertices : register(t16);
FX_VK(15) cbuffer ContrailState { float4 stripState[10], globalInputs[16]; };
#else
#define FX_TRAIL 1
#include "pool_fetch.hlsli"
float rows[8] : register(c16);
float4 stripState[10] : register(c33);
#endif

int trail_address(int profile)
{
    return (int)rows[(int)round(profile / 16)] * 16 + (int)floor(fmod(profile+0.5,16));
}

float3 trail_center(int id)
{
#ifdef pc
    return vertices[id].centerAge.xyz;
#else
    float4 location;
    asm { vfetch location, id, position0 };
    return location.xyz;
#endif
}

TrailVertex default_vs(
#ifdef pc
    uint strip : SV_InstanceID, uint vertex : SV_VertexID)
#else
    int vertex : INDEX)
#endif
{
    float count = stripState[3].x;
#ifdef pc
    int profile = vertex / 2;
    int side = vertex & 1;
#else
    int strip = floor((vertex+0.5)/(count*2));
    float localId = vertex - strip*(count*2);
    int profile = floor((localId+0.5)/2);
    int side = localId-profile*2;
#endif
    int address = trail_address(profile);
#ifdef pc
    TrailRecord r = vertices[address];
    float4 center = r.centerAge, dim = half_quad(r.dimensions), paint = unit_quad(r.paint);
    float4 tint = unpack_color(r.color), birth = unpack_color(r.birthColor);
    float alpha = half_pair(r.velocity.y).y;
    float arc = half_pair(r.life).x;
#else
    float4 fields[8];
    fetch_fields(address, fields);
    float4 center=fields[0], dim=fields[3], paint=fields[4], tint=fields[6], birth=fields[7];
    float alpha=fields[1].w, arc=fields[5].x;
#endif
    TrailVertex o = (TrailVertex)0;
    if (!(center.w >= 1))
    {
        int neighbor = profile >= count-1 ? -1 : 1;
        float3 direction = neighbor * (trail_center(trail_address(profile+neighbor))-center.xyz);
        float3 sideAxis = cross(direction,float3(0,0,1));
        float3 upAxis;
        if (all(sideAxis==0)) { sideAxis = float3(0,1,0); upAxis = float3(1,0,0); }
        else { sideAxis = normalize(sideAxis); upAxis = normalize(cross(sideAxis,direction)); }
        bool ribbon = stripState[0].x == 0;
        float3 u = ribbon ? normalize(cross(center.xyz-FX_EYE,direction)) : sideAxis;
        float3 v = ribbon ? normalize(cross(u,direction)) : upAxis;
        float s,c;
        sincos(6.28318530718*paint.x,s,c);
        float3 ru = c*u+s*v, rv = -s*u+c*v;
        float perimeter;
        float2 offset;
        if (ribbon || stripState[0].x == 1)
        {
            perimeter = side-0.5;
            offset = strip == 0 ? float2(perimeter,0) : float2(0,perimeter);
        }
        else
        {
            float fraction = (strip+side)/stripState[1].x;
            sincos(6.28318530718*fraction,s,c);
            offset = 0.5*float2(c,-s);
            perimeter = fraction-0.5;
        }
        offset *= dim.x;
        float3 world = center.xyz + (offset.x*ru+offset.y*rv) + (dim.z*sideAxis+dim.w*upAxis);
        o.pos = mul(float4(world,1),View_Projection);
        o.pattern.xy = float2(arc,perimeter)*stripState[4].xy + float2(0,0.5)
                     + stripState[7].x*stripState[5].xy + stripState[6].xy;
        o.pattern.z = paint.z;
        o.haze.w = paint.y;
        o.tint = tint;
        o.tint.rgb *= dim.y * birth.rgb * exp2(birth.w);
        o.tint.a *= alpha;
        float3 transmission;
#ifdef FX_TEMPLATE_TRAIL
        transmission = 1;
        if (category_fog == category_fog_option_on)
#endif
            fx_aerial(FX_EYE,world,transmission,o.haze.rgb);
        o.haze.rgb *= fxExposure.x;
        o.tint.rgb *= transmission;
#ifdef FX_TEMPLATE_TRAIL
        if (category_blend_mode == category_blend_mode_option_additive ||
            category_blend_mode == 8)
            o.tint.rgb *= luminousExposure.y;
        else if (category_blend_mode != category_blend_mode_option_multiply)
            o.tint.rgb *= fxExposure.x;
        if (category_blend_mode == category_blend_mode_option_additive ||
            category_blend_mode == category_blend_mode_option_multiply)
            o.haze.rgb = 0;
#endif
        float4 fade = stripState[9];
        if (FX_FLAG(stripState[2].x,5)) o.tint.a *= saturate(fade.x*(arc-fade.y));
        if (FX_FLAG(stripState[2].x,6))
            o.tint.a *= saturate(fade.z*(acos(abs(dot(CAMERA_FORWARD,normalize(cross(ru,rv)))))-fade.w));
    }
    return o;
}
#endif

#ifdef PIXEL_SHADER
CrAccumOut default_ps(TrailVertex v)
{
    float4 layer = FX_BIASED(base_map,v.pattern.xy);
    layer.a = threshold_alpha(v.haze.w,layer.a);
    layer *= v.tint;
    layer.rgb = lerp(1,layer.rgb,layer.a);
#ifdef pc
    layer.rgb *= layer.a;
#endif
    return fx_accumulate(layer);
}
#endif
