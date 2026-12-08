#ifndef CR_ORGANISM
#define CR_ORGANISM

float3 cr_subsurface_normal(CrShading s,float3 dir,float alpha)
{
    return normalize(lerp(s.originalNormal,s.n,SC_P(subsurface_normal_detail).x)
                    +dir*(SC_P(subsurface_propagation_bias).x*alpha));
}

#if SC_STATIC
void cr_organism(CrShading s,CrProbe p,CrSun sun,inout float3 diffuse,out float3 shine,
                 out float4 env,out float3 incident)
{
    float4 skin = SC_BIASED(specular_map,s.uv);
    float power = skin.a*SC_P(specular_power).x;
    CrLobes local = (CrLobes)0;
    if (!CR_FLAG(no_dynamic_lights))
        local = cr_point_lights(s.world,s.n,s.reflected,power*dot(skin.rgb,skin.rgb),false);
    diffuse = (local.diffuse+diffuse)*SC_P(diffuse_coefficient).x*SC_P(diffuse_tint).rgb;
    float3 key = cr_phong(dot(s.reflected,sun.dir),power,sun.energy);
    float3 area = max(-0.3805236*mul(p.gradient,s.reflected),0);
    shine = ((key+local.glossy*0.33)*SC_P(analytical_specular_coefficient).x
           + area*SC_P(area_specular_coefficient).x)*SC_P(specular_tint).rgb*skin.rgb;
    env = float4(SC_P(environment_map_tint).rgb*SC_P(environment_map_coefficient).x*skin.rgb,1);
    incident = s.transfer.z;
    float ao = SC_BIASED(occlusion_parameter_map,s.uv).x;
    if (SC_P(rim_coefficient).x > 0.01)
    {
        float start = SC_P(rim_start).x;
        float edge = saturate((saturate(1-dot(s.eye,s.n))-start)/max(1-start,0.001));
        float3 rim = sun.energy*(edge > 0 ? pow(edge,SC_P(rim_power).x) : (SC_P(rim_power).x <= 0 ? 1 : 0))*SC_P(rim_tint).rgb*SC_P(rim_coefficient).x;
        shine += rim*SC_P(rim_maps_transition_ratio).x*skin.rgb;
        diffuse += rim*(1-SC_P(rim_maps_transition_ratio).x);
    }
    if (SC_P(ambient_coefficient).x > 0.01)
        diffuse += ao*p.dc*SC_P(ambient_tint).rgb*SC_P(ambient_coefficient).x;
    if (SC_P(subsurface_coefficient).x > 0.01)
    {
        float4 scatter = SC_BIASED(subsurface_map,s.uv);
        float3 dir = cr_subsurface_normal(s,sun.dir,scatter.a);
        float3 indirect = max(-0.3805236*mul(p.gradient,dir),0);
        if (!CR_FLAG(no_dynamic_lights))
            indirect += cr_point_lights(s.world,s.originalNormal,float3(0,0,1),power,false).diffuse;
        shine += indirect*SC_P(subsurface_tint).rgb*SC_P(subsurface_coefficient).x*scatter.rgb*ao;
    }
    if (SC_P(transparence_coefficient).x > 0.01)
    {
        float4 trans = SC_BIASED(transparence_map,s.uv);
        float3 light = max(0.3805236*mul(p.gradient,s.eye),0);
#ifdef pc
        light += cr_point_lights(s.world,-s.eye,0,1,true).diffuse;
#endif
        float bias = SC_P(transparence_normal_bias).x;
        float alignment = dot(s.eye,normalize(lerp(s.originalNormal,s.n,SC_P(transparence_normal_detail).x)));
        if (bias<0) alignment = 1-alignment;
        shine += light*saturate(1-alignment*abs(bias*trans.a))*SC_P(transparence_tint).rgb
               * SC_P(transparence_coefficient).x*trans.rgb;
    }
    shine *= SC_P(final_tint).rgb;
    diffuse *= SC_P(final_tint).rgb;
}
#else
float3 cr_organism_direct(CrShading s, CrSun sun)
{
    float4 skin = SC_BIASED(specular_map,s.uv);
    float power = skin.a*SC_P(specular_power).x*dot(skin.rgb,skin.rgb);
    float cosine = dot(sun.dir,s.reflected);
    float3 gleam = cosine>0 ? pow(cosine,power)*sun.energy*(power*0.33) : 0;
    float3 light = gleam*SC_P(analytical_specular_coefficient).x*SC_P(specular_tint).rgb*skin.rgb;
    if (SC_P(subsurface_coefficient).x>0.01)
    {
        float4 scatter = SC_BIASED(subsurface_map,s.uv);
        float3 dir = cr_subsurface_normal(s,sun.dir,scatter.a);
        light += saturate(dot(sun.dir,dir))*sun.energy*SC_P(subsurface_tint).rgb
               * SC_P(subsurface_coefficient).x*scatter.rgb*SC_BIASED(occlusion_parameter_map,s.uv).x;
    }
    light += saturate(dot(sun.dir,s.n))*sun.energy*SC_P(diffuse_coefficient).x*SC_P(diffuse_tint).rgb*s.pigment;
    return light*SC_P(final_tint).rgb;
}
#endif
#endif
