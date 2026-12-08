#ifndef CR_MATERIAL_MODELS
#define CR_MATERIAL_MODELS
#include "specular.hlsli"
#if category_material_model == 6
#include "organism.hlsli"
#endif

#if SC_STATIC
struct CrMaterialLight
{
    float3 diffuse;
    float4 specular;
    float4 env;
    float3 incident;
};

CrMaterialLight cr_material(CrShading s, CrProbe p, CrSun sun, float3 baked)
{
    CrMaterialLight light = (CrMaterialLight)0;
    light.env = float4(1,1,1,0);
#if category_material_model == 4
    return light;
#elif category_material_model == 6
    light.diffuse = baked;
    cr_organism(s,p,sun,light.diffuse,light.specular.rgb,light.env,light.incident);
#else
    float power = 1;
#if category_material_model == 1
#ifdef pc
    if (p_shader_pc_specular_enabled == 0)
    {
        light.diffuse = cr_diffuse_sh(p,s.n)*s.transfer.x;
        light.env = 0;
        return light;
    }
#endif
    float4 coat = cr_cook_parameters(s.uv);
    float3 tint = SC_P(specular_tint).rgb;
    float3 f0 = s.pigment*coat.g + SC_P(fresnel_color).rgb*(1-coat.g);
    float3 direct = cr_beckmann(s,sun,f0,coat.a);
    power = cr_shininess(SC_P(roughness).x);
#elif category_material_model == 2
    float3 tint;
    cr_phong_parameters(s,power,tint);
    float3 direct = cr_phong(dot(s.reflected,sun.dir),power,sun.energy)*tint;
#elif category_material_model == 5 || category_material_model == 7
    float width = SC_P(roughness).x;
    power = cr_shininess(width);
#endif
#if category_material_model == 1 || category_material_model == 2
    if (SC_P(analytical_anti_shadow_control).x > 0)
        direct *= pow(max(1-cr_ambient_fraction(p,sun),1e-6f),100*SC_P(analytical_anti_shadow_control).x);
#endif
    CrLobes local = (CrLobes)0;
    if (!CR_FLAG(no_dynamic_lights))
        local = cr_point_lights(s.world,s.n,s.reflected,power,false);
    light.diffuse = local.diffuse + baked*s.transfer.x;
#if category_material_model == 0 || category_material_model == 3
    light.incident = 0.282094815*p.dc;
#elif category_material_model == 1
    float3 gloss = cr_integrated_specular(s,p,sun,f0,coat.a);
    float mask = s.mask*coat.r;
    light.incident = gloss*s.transfer.z*tint;
    light.env = float4((coat.b*mask).xxx,coat.a);
    light.specular.rgb = mask*tint*((local.glossy*f0+direct)*SC_P(analytical_specular_contribution).x
                        + max(gloss,0)*SC_P(area_specular_contribution).x)*s.transfer.z;
    light.diffuse *= CR_FLAG(use_material_texture) ? 1-coat.r : SC_P(diffuse_coefficient).x;
#elif category_material_model == 2
    float3 r = s.reflected;
    float3 gloss = p.dc.r*0.4231425 - 0.3805236*mul(p.gradient,r);
#if !defined(pc) || (CR_PASS != 3 && CR_PASS != 4)
    [branch] if (CR_FLAG(order3_area_specular))
        gloss -= 0.4018891*mul(p.mixed,r*r.yzx)+0.2009446*mul(p.diagonal,float4(r*r,1.0/3));
#endif
    gloss *= tint;
    float mask = s.mask*SC_P(specular_coefficient).x;
    light.incident = gloss*s.transfer.z;
    light.env = float4((SC_P(environment_map_specular_contribution).x*mask).xxx, max(0.01,1.01-power/200));
    light.specular.rgb = mask*((local.glossy+max(direct,0))*SC_P(analytical_specular_contribution).x
                       + max(gloss*SC_P(area_specular_contribution).x,0))*s.transfer.z;
    light.diffuse *= SC_P(diffuse_coefficient).x;
#elif category_material_model == 5 || category_material_model == 7
    light.diffuse = (baked+local.diffuse)*SC_P(diffuse_coefficient).x;
#if category_material_model == 5
    float3 gloss = 0;
    if (SC_P(area_specular_contribution).x > 0) gloss = cr_rough_area(p,s.reflected,width,false);
#else
    float3 gloss = cr_rough_area(p,s.reflected,width,CR_FLAG(order3_area_specular));
#endif
    float3 direct = 0;
    if (SC_P(analytical_specular_contribution).x > 0)
        direct = cr_rough_sun(dot(sun.dir,s.reflected),width,sun.energy);
    float mask = s.mask*SC_P(specular_coefficient).x;
    light.specular.rgb = (gloss*SC_P(area_specular_contribution).x+
                          direct*SC_P(analytical_specular_contribution).x+local.glossy)*mask;
#if category_material_model == 5
    float base = SC_P(fresnel_coefficient).x;
    float glance = max(1-max(dot(s.n,s.eye),0),0);
    float edge = base+(1-base)*(glance > 0 ? pow(glance,SC_P(fresnel_curve_steepness).x) : (SC_P(fresnel_curve_steepness).x <= 0 ? 1 : 0))
                 + SC_P(fresnel_curve_bias).x;
    light.specular.a = edge;
    light.env = float4((mask*edge).xxx,width);
    light.incident = p.dc;
#else
    light.specular.rgb *= SC_P(specular_tint).rgb;
    light.env = float4((mask*SC_P(environment_map_specular_contribution).x).xxx,width);
    light.incident = gloss*s.transfer.z;
#endif
#endif
#endif
    return light;
}
#else
float3 cr_direct_material(CrShading s,CrSun sun)
{
    float3 result = sun.energy*dot(sun.dir,s.n)*s.pigment;
#if category_material_model == 1 || category_material_model == 2
    result *= SC_P(diffuse_coefficient).x;
    float3 weight = s.mask*SC_P(specular_coefficient).x*SC_P(analytical_specular_contribution).x;
#if category_material_model == 1
    weight *= SC_P(specular_tint).rgb;
#endif
    if (dot(weight,weight)>0.0001)
    {
#if category_material_model == 1
        float4 coat = cr_cook_parameters(s.uv);
        float3 f0 = s.pigment*coat.g+SC_P(fresnel_color).rgb*(1-coat.g);
        result += cr_beckmann(s,sun,f0,coat.a)*weight;
#else
        float power;
        float3 tint;
        cr_phong_parameters(s,power,tint);
        result += cr_phong(dot(sun.dir,s.reflected),power,sun.energy)*tint*weight;
#endif
    }
#elif category_material_model == 6
    result = cr_organism_direct(s,sun);
#endif
    return result;
}
#endif
#endif
