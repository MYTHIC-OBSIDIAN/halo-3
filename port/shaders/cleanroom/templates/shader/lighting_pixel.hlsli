#include "material_bindings.hlsli"
#include "hlsl_vertex_types.hlsli"
#include "lighting.hlsli"
#include "lightmaps.hlsli"
#include "material_models.hlsli"
#include "render_target.hlsli"

#ifdef pc
Texture2D<float4> albedo_texture : register(t16);
Texture2D<float4> normal_texture : register(t17);
#define CR_EMISSION_GAIN g_alt_exposure.x
#else
float4 crOtherExposure : register(c12);
float2 crTile : register(c108);
bool actually_calc_albedo : register(b0);
sampler crPigment : register(s10);
sampler crNormal : register(s11);
#define CR_EMISSION_GAIN crOtherExposure.x
#endif

float4 cr_surface(CrLightingVaryings pixel,out CrShading s,out float coverage)
{
    s = (CrShading)0;
    s.eye = normalize(pixel.toEye);
    s.world = Camera_Position_PS-pixel.toEye;
    s.originalNormal = pixel.n.xyz;
    float3x3 frame = float3x3(pixel.t,pixel.b,pixel.n.xyz);
    s.uv = sc_displace(pixel.uv.xy,mul(frame,s.eye));
    coverage = sc_coverage(s.uv);
    float4 pigment;
#if SC_FORWARD
    if (actually_calc_albedo)
    {
        s.n = sc_world_normal(s.uv,frame);
        pigment = sc_albedo(s.uv,s.n);
    }
    else
#endif
    {
#ifdef pc
        int3 cell = int3(pixel.position.xy,0);
        s.n = normal_texture.Load(cell).xyz*2-1;
        pigment = albedo_texture.Load(cell);
#else
        float2 cell = pixel.position.xy+crTile;
        float4 packed;
        asm {
            tfetch2D packed,cell,crNormal,UnnormalizedTextureCoords=true,FetchValidOnly=false,MagFilter=point,MinFilter=point,MipFilter=point,AnisoFilter=disabled
            tfetch2D pigment,cell,crPigment,UnnormalizedTextureCoords=true,MagFilter=point,MinFilter=point,MipFilter=point,AnisoFilter=disabled
        };
        s.n = packed.xyz*2-1;
#endif
    }
    s.pigment = pigment.rgb;
#if category_specular_mask == 1
    s.mask = pigment.a;
#elif category_specular_mask == 2 || category_specular_mask == 3
    float4 transform = SC_P(specular_mask_texture_xform);
    s.mask = SC_SAMPLE(specular_mask_texture,s.uv*transform.xy+transform.zw).a;
#else
    s.mask = 1;
#endif
    return pigment;
}

#if SC_STATIC
#if CR_PASS >= 6 && CR_PASS <= 8
#define CR_PIXEL_ENTRY static_prt_ps
#else
#define CR_PIXEL_ENTRY CR_JOIN(entry_point,_ps)
#endif
CrAccumOut CR_PIXEL_ENTRY(CrLightingVaryings input)
{
    CrProbe probe;
    CrSun sun;
    cr_read_probe(input,probe,sun);
    CrShading s;
    float coverage;
    float4 rgba = cr_surface(input,s,coverage);
    float n2 = dot(s.n,s.n);
#if !defined(pc) || defined(SC_PORT_RETAIL)
#if CR_PASS == 4 && category_material_model == 2
    float n4 = n2*n2;
    sun.energy *= n4*n4;
#else
    sun.energy *= pow(n2,8);
#endif
#if CR_PASS == 3 || CR_PASS == 4
    if (n2<0.99) s.mask = 0;
#endif
#endif
    s.n /= sqrt(max(n2,1e-12f));
    s.reflected = (dot(s.eye,s.n)*s.n-s.eye)*2 + s.eye;
#if CR_PASS >= 6 && CR_PASS <= 8
    s.transfer = input.transfer;
#else
    s.transfer = float4(1,1,1,dot(input.n.xyz,sun.dir));
#endif
#if CR_PASS == 3 || CR_PASS == 4
    float3 diffuse = cr_diffuse_with_sun(probe,sun,s.n);
#else
    float3 diffuse = cr_diffuse_sh(probe,s.n);
#endif
    CrMaterialLight lit = cr_material(s,probe,sun,diffuse);
    float3 bloom = 0, env = 0;
#if SC_ENV
    env = sc_environment(s.reflected,lit.env,max(lit.incident,0.001),bloom);
#endif
    float3 glow = sc_emission(s.uv,rgba.rgb)*CR_EMISSION_GAIN;
    float4 color;
    color.a = sc_blend_alpha(coverage,rgba.a);
#if SC_MULTIPLY
    color.rgb = (rgba.rgb+glow)*(category_blend_mode==4 ? 2 : 1);
#else
#if category_material_model == 5
    color.rgb = lit.diffuse*rgba.rgb*rgba.a+glow+env+lit.specular.rgb;
    color.a = saturate(lit.specular.a+rgba.a);
#else
    color.rgb = lit.diffuse*rgba.rgb+lit.specular.rgb+glow+env;
#endif
#if defined(pc) && CR_PASS == 4
    float3 haze = float3(input.uv.zw,input.trans.w);
#else
    float3 haze = input.haze;
#endif
    color.rgb *= input.trans.xyz;
#if category_blend_mode != 1
    color.rgb += haze;
#endif
    color.rgb *= g_exposure.x;
#endif
#if category_environment_mapping == 3 && SC_MULTIPLY
    return sc_surface_targets(color,true,true);
#elif category_environment_mapping == 3
    return sc_targets(color,true,true,bloom,true);
#else
    return cr_targets(color,true,true);
#endif
}
#else
#include "shadow_filter.hlsli"
#if CR_PASS == 9
#define CR_PIXEL_ENTRY dynamic_light_ps
#else
#define CR_PIXEL_ENTRY dynamic_light_cine_ps
#endif
CrAccumOut CR_PIXEL_ENTRY(CrLightingVaryings input)
{
    CrSun sun;
    float4 pos = CR_LIGHT(0,0);
    float3 delta = pos.xyz - (Camera_Position_PS-input.toEye);
    sun.energy = cr_lookup_light(0,pos,delta,dot(delta,delta),sun.dir);
    float3 shadow = input.shadow.xyz/input.shadow.w;
#ifdef pc
    float4 gel = p_lighting_constant_4;
#else
    float4 gel = crGelTransform;
#endif
    sun.energy *= SC_SAMPLE(dynamic_light_gel_texture,sc_uv(shadow.xy,gel)).rgb;
    CrShading s;
    float coverage;
    float4 rgba = cr_surface(input,s,coverage);
    s.reflected = -normalize(reflect(s.eye,s.n));
    s.transfer.w = 1;
    float3 rgb = cr_direct_material(s,sun);
#if !defined(pc) || defined(SC_PORT_RETAIL)
    rgb *= pow(dot(s.n,s.n),8);
#endif
    float visibility = 1;
    if (dynamic_light_shadowing)
    {
        if (dot(rgb,rgb)>0) visibility = cr_shadow_filter(shadow);
    }
    return cr_targets(float4(rgb*g_exposure.x*visibility,sc_blend_alpha(coverage,rgba.a)),true,false);
}
#endif
