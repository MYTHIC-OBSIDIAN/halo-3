float4 layer_weights(float2 uv)
{
#if (WT_COUNT == 1 && !WT_MORPH) || (WT_PASS != 1 && !WT_GLOSSY)
    // Resolve the count in the preprocessor. XDK bool sums have boolean type.
#if WT_COUNT == 4
    return .25;
#elif WT_COUNT == 3
    return 1.0/3.0;
#elif WT_COUNT == 2
    return .5;
#else
    return 1;
#endif
#else
    float4 channels = WT_SAMPLE(blend_map, material_uv(uv, MP_blend_map_xform));
#if WT_MORPH
    float morph = saturate((channels.a - MP_transition_threshold.x) * MP_transition_sharpness.x);
    channels = lerp(float4(channels.rgb, 0), MP_dynamic_material, morph);
#endif
    float total = 0;
#if WT_M0 != 2
    total += channels.x;
#endif
#if WT_M1 != 2
    total += channels.y;
#endif
#if WT_M2 != 2
    total += channels.z;
#endif
#if WT_M3 != 2
    total += channels.w;
#endif
    // An all-zero blend map: Xenos multiplies 0 by rcp(0) and gets 0 weights; IEEE GPUs get NaN.
    return total > 0 ? channels / total : (float4)0;
#endif
}

#if WT_PASS == 1
#define WT_LAYER_SAMPLE_INNER(n,uv) WT_SAMPLE(n,material_uv(uv,MP_##n##_xform))
#define WT_LAYER_SAMPLE(n,i,uv) WT_LAYER_SAMPLE_INNER(n##_m_##i,uv)
#if WT_COUNT == 1 && !defined(pc)
// Xenos packs the single-layer detail and normal fetch coordinates in VU order.
float4 sample_layer_vu(sampler2D tex, float2 uv, float4 transform)
{
    float2 vu = uv.yx * transform.yx + transform.wz;
    return tex2D(tex, vu.yx);
}
#define WT_DETAIL_INNER(n,uv) sample_layer_vu(MT_##n,uv,MP_##n##_xform)
#define WT_LAYER_DETAIL(n,i,uv) WT_DETAIL_INNER(n##_m_##i,uv)
#else
#define WT_LAYER_DETAIL(n,i,uv) WT_LAYER_SAMPLE(n,i,uv)
#endif
#if WT_COUNT < 4
#define WT_DETAIL_NORMAL(i,uv) WT_LAYER_DETAIL(detail_bump,i,uv).xy
#else
#define WT_DETAIL_NORMAL(i,uv) float2(0,0)
#endif

#define WT_ALBEDO_LAYER(i) \
void accumulate_##i(float2 uv, float w, inout float4 color, inout float3 direction) \
{ \
    if (w > 0) \
    { \
        float4 grain = WT_LAYER_DETAIL(detail_map,i,uv); \
        float4 paint = WT_LAYER_SAMPLE(base_map,i,uv); \
        color += paint * grain * w; \
        float2 slope = WT_LAYER_DETAIL(bump_map,i,uv).xy + WT_DETAIL_NORMAL(i,uv); \
        direction += float3(slope, sqrt(1 - saturate(slope.x*slope.x + slope.y*slope.y))) * w; \
    } \
}
#if WT_M0 != 2
WT_ALBEDO_LAYER(0)
#endif
#if WT_M1 != 2
WT_ALBEDO_LAYER(1)
#endif
#if WT_M2 != 2
WT_ALBEDO_LAYER(2)
#endif
#if WT_M3 != 2
WT_ALBEDO_LAYER(3)
#endif

#else
struct Surface
{
    float diffuse;
    float gloss;
    float fresnel;
    float mass;
    float4 tint;
    float direct;
    float ambient;
    float reflection;
};

#if WT_DYNAMIC
#define WT_INDIRECT(i,w)
#else
#if WT_ENV
#define WT_ENV_WEIGHT(i,w) s.reflection += w * MP_environment_specular_contribution_m_##i.x;
#else
#define WT_ENV_WEIGHT(i,w)
#endif
#define WT_INDIRECT(i,w) s.ambient += w * MP_area_specular_contribution_m_##i.x; WT_ENV_WEIGHT(i,w)
#endif

#define WT_GLOSS_LAYER(i) \
void mix_##i(float weight, inout Surface s) \
{ \
    float dye = MP_albedo_specular_tint_blend_m_##i.x; \
    float strength = weight * MP_specular_coefficient_m_##i.x; \
    s.diffuse += weight * MP_diffuse_coefficient_m_##i.x; \
    s.mass += weight; \
    s.gloss += weight * MP_specular_power_m_##i.x; \
    s.fresnel += weight * MP_fresnel_curve_steepness_m_##i.x; \
    s.tint.rgb += weight * MP_specular_tint_m_##i.rgb * (1-dye); \
    s.tint.a += weight * dye; \
    s.direct += strength * MP_analytical_specular_contribution_m_##i.x; \
    WT_INDIRECT(i,strength) \
}
#if WT_M0 == 1
WT_GLOSS_LAYER(0)
#endif
#if WT_M1 == 1
WT_GLOSS_LAYER(1)
#endif
#if WT_M2 == 1
WT_GLOSS_LAYER(2)
#endif
#if WT_M3 == 1
WT_GLOSS_LAYER(3)
#endif

Surface read_surface(float2 uv)
{
    Surface s = (Surface)0;
    s.mass = .001;
    s.gloss = .001;
    s.fresnel = .005;
    float4 w = layer_weights(uv);
#if WT_M0 == 1
    mix_0(w.x,s);
#elif WT_M0 == 0
    s.diffuse += w.x;
#endif
#if WT_M1 == 1
    mix_1(w.y,s);
#elif WT_M1 == 0
    s.diffuse += w.y;
#endif
#if WT_M2 == 1
    mix_2(w.z,s);
#elif WT_M2 == 0
    s.diffuse += w.z;
#endif
#if WT_M3 == 1
    mix_3(w.w,s);
#elif WT_M3 == 0
    s.diffuse += w.w;
#endif
#if WT_GLOSSY
    float norm = 1.0 / max(s.mass, .001);
    s.gloss *= norm;
    s.fresnel *= norm;
#endif
    return s;
}
#endif
