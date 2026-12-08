#ifndef CR_MATERIAL_SPECULAR
#define CR_MATERIAL_SPECULAR

struct CrShading
{
    float3 n, originalNormal, eye, reflected, world;
    float3 pigment;
    float2 uv;
    float mask;
    float4 transfer;
};

float3 cr_phong(float lobeCos, float power, float3 irradiance)
{
    if (lobeCos <= 0) return 0;
    return pow(lobeCos,power)*((power+1)/6.2832)*irradiance;
}
float cr_shininess(float width)
{
#ifdef pc
    if (width == 0) return 0;
#endif
    return 0.27291*pow(width,-2.1973);
}

#if category_material_model == 1
float4 cr_cook_parameters(float2 uv)
{
    float4 params = float4(SC_P(specular_coefficient).x,SC_P(albedo_blend).x,
#if SC_STATIC
        SC_P(environment_map_specular_contribution).x,
#else
        0,
#endif
        SC_P(roughness).x);
    if (CR_FLAG(use_material_texture)) params = SC_COLOR(material_texture,uv);
    return params;
}

float3 cr_beckmann(CrShading s, CrSun sun, float3 f0, float width)
{
    float nv = dot(s.n,s.eye);
    float visible = min(nv,dot(s.n,sun.dir));
    if (visible <= 0) return 0.00001;
    float3 h = normalize(s.eye+sun.dir);
    float nh = dot(s.n,h), vh = dot(s.eye,h);
    float geometry = saturate(2*nh*visible/(saturate(vh)+0.00001));
    float3 root = sqrt(min(f0,0.999));
    float3 eta = (1+root)/(1-root);
    float3 g = sqrt(eta*eta+vh*vh-1);
    float3 plus = g+vh, minus = g-vh;
    float3 ratio = (vh*plus-1)/(vh*minus+1);
    float3 fresnel = 0.5*(minus*minus/(plus*plus+0.00001))*(1+ratio*ratio);
    float m = max(width,0.05), nh2 = nh*nh;
    float d = exp((nh2-1)/(m*m*nh2))/(m*m*nh2*nh2+0.00001);
    return sun.energy * min(d*geometry/(3.14159265*nv+0.00001)*fresnel,1+s.transfer.w);
}

#if SC_STATIC
float3 cr_integrated_specular(CrShading s, CrProbe p, CrSun sun, float3 f0, float width)
{
    float3 z = s.n, x = normalize(s.eye-z*dot(s.eye,z)), y = cross(z,x);
    float2 uv = float2(dot(s.eye,x) + 0.015625,max(width,0.05));
    float atten = max(dot(sun.dir,s.reflected),0)*0.65 + 0.35;
    float4 spec = SC_SAMPLE(g_sampler_cc0236,uv), schlick = SC_SAMPLE(g_sampler_dd0236,uv);
    float3 zTerm = -mul(p.gradient,z), xTerm = mul(p.gradient,x);
    float3 base = spec.x*p.dc + (spec.y*zTerm + spec.z*xTerm)*atten;
    float3 edge = schlick.x*p.dc + (schlick.y*zTerm + schlick.z*xTerm)*atten;
    [branch] if (CR_FLAG(order3_area_specular))
    {
        float3 q6 = -1.7320508*(mul(p.mixed,z*z.yzx) + 0.5*mul(p.diagonal,float4(z*z,1.0/3)));
        float3 q7 = mul(p.mixed,x*z.yzx+x.yzx*z)+mul(p.diagonal,float4(x*z,0));
        float3 q8 = -mul(p.mixed,x*x.yzx-y*y.yzx)-mul(p.diagonal,float4(0.5*(x*x-y*y),0));
        float4 high = SC_SAMPLE(g_sampler_c78d78,uv);
        // Linear lightmaps supply zero high-band coefficients. Preserve the
        // products here so DXIL also retains the optional lookup in this path.
#if defined(pc) && !defined(SC_PORT_RETAIL) && (CR_PASS == 3 || CR_PASS == 4)
        precise
#endif
        float3 upperBase = (spec.w*q6+high.x*q7+high.y*q8)*atten;
#if defined(pc) && !defined(SC_PORT_RETAIL) && (CR_PASS == 3 || CR_PASS == 4)
        precise
#endif
        float3 upperEdge = (schlick.w*q6+high.z*q7+high.w*q8)*atten;
        base += upperBase;
        edge += upperEdge;
    }
    return base*f0 + (1-f0)*edge*0.01;
}
#endif
#elif category_material_model == 2
void cr_phong_parameters(CrShading s,out float power,out float3 tint)
{
    float glance = max(1-max(dot(s.n,s.eye),0),0);
    float edge = glance > 0 ? pow(glance,SC_P(fresnel_curve_steepness).x) : (SC_P(fresnel_curve_steepness).x <= 0 ? 1 : 0);
    power = lerp(SC_P(normal_specular_power).x,SC_P(glancing_specular_power).x,edge);
    tint = lerp(lerp(SC_P(normal_specular_tint).rgb,SC_P(glancing_specular_tint).rgb,edge),
                s.pigment,SC_P(albedo_specular_tint_blend).x);
}
#endif

#if SC_STATIC && (category_material_model == 7 || category_material_model == 5)
float3 cr_rough_sun(float cosine,float width,float3 energy)
{
    if (cosine <= 0) return (float3)0;
    float c = cosine;
    float w2 = width*width, c2 = c*c;
    float falloff = (1-c2)/max(c2,1e-12f);
#ifdef pc
    falloff = w2 != 0 ? falloff/w2 : 0;
#else
    falloff /= w2;
#endif
    return 3.1415926*w2*c*c2*exp(-falloff)*energy;
}
float3 cr_rough_area(CrProbe p,float3 dir,float w,bool quadratic)
{
    float first = -0.60*(0.5128945834-0.1407369526*w-0.00266006662*w*w);
    float3 value = p.dc*0.282095 + mul(p.gradient,dir)*first;
    [branch] if (quadratic)
    {
        float second = -0.5*(0.7212524717-0.5541015389*w+0.07960539966*w*w);
        value += second*(mul(p.mixed,dir*dir.yzx)+mul(p.diagonal,float4(dir*dir,1.0/3)));
    }
    return max(value,0);
}
#endif
#endif
