#ifndef CR_INCIDENT_LIGHTING
#define CR_INCIDENT_LIGHTING
#ifdef pc

SC_BUFFER(9) cbuffer LightingPS CR_SLOT_LightingPS
{
    float4 p_lighting_constant_0;
    float4 p_lighting_constant_1;
    float4 p_lighting_constant_2;
    float4 p_lighting_constant_3;
    float4 p_lighting_constant_4;
    float4 p_lighting_constant_5;
    float4 p_lighting_constant_6;
    float4 p_lighting_constant_7;
    float4 p_lighting_constant_8;
    float4 p_lighting_constant_9;
};
SC_BUFFER(14) cbuffer SimpleLightsPS
{
    float simple_light_count;
    float3 simple_light_count_pad;
#ifdef SC_PORT_RETAIL
    float4 simple_lights[16][5];
#else
    float4 simple_lights[8][5];
#endif
};
#define CR_LIGHT(i,k) simple_lights[i][k]
#else
float3 Camera_Position_PS : register(c16);
int simple_light_count : register(i0);
float4 simple_lights[80] : register(c18);
// The console stream advances by one register per iteration.
#define CR_LIGHT(i,k) simple_lights[(i)+(k)]
#endif

struct CrProbe
{
    float3 dc;
    float3x3 gradient;
    float3x3 mixed;
    float3x4 diagonal;
};
struct CrSun { float3 dir, energy; };
struct CrLobes { float3 diffuse, glossy; };

float3 cr_lookup_light(int i, float4 pos, float3 delta, float squared, out float3 dir)
{
    float4 axis = CR_LIGHT(i,1), lamp = CR_LIGHT(i,2);
    float4 curve = CR_LIGHT(i,3);
    dir = delta*rsqrt(squared);
    float2 attenuation = float2(1.0/(squared+pos.w),dot(dir,axis.xyz))*curve.xy+curve.zw;
#ifdef pc
    attenuation = max(attenuation,0.0001);
    attenuation.y = pow(attenuation.y,lamp.w)+axis.w;
    attenuation = saturate(attenuation);
#else
    attenuation = max(attenuation,0);
    attenuation.y = pow(attenuation.y,lamp.w)+axis.w;
#endif
    return lamp.rgb*(attenuation.x*attenuation.y);
}

CrLobes cr_point_lights(float3 world, float3 n, float3 reflection, float power, bool unshaded)
{
    CrLobes lobes = (CrLobes)0;
    [loop] for (int i=0; i<simple_light_count; ++i)
    {
        float4 pos = CR_LIGHT(i,0);
        float3 delta = pos.xyz-world;
        float squared = dot(delta,delta);
        if (squared>=CR_LIGHT(i,4).x) continue;
        float3 dir;
        float3 energy = cr_lookup_light(i,pos,delta,squared,dir);
        lobes.diffuse += energy * (unshaded ? 1 : max(0.05,dot(n,dir)));
        float cosR = max(dot(dir,reflection),0);
#ifdef pc
        float highlight = power == 0 ? 1 : pow(cosR,power);
#else
        float highlight = pow(cosR,power);
#endif
        lobes.glossy += energy*highlight;
    }
    lobes.glossy *= power;
    return lobes;
}

float3 cr_diffuse_sh(CrProbe p, float3 n)
{
    float3 axial = mul(p.diagonal,float4(n*n,1.0/3.0));
    return (0.886227*p.dc - 1.023328*mul(p.gradient,n) -
        0.858086*mul(p.mixed,n*n.yzx) - 0.429043*axial)/3.14159265;
}

float3 cr_diffuse_with_sun(CrProbe p, CrSun sun, float3 n)
{
    p.dc -= 0.2820948*sun.energy;
    [unroll] for (int i=0;i<3;++i)
        p.gradient[i] -= (-0.4886025*sun.dir)*sun.energy[i];
    return (0.886227*p.dc - 1.023328*mul(p.gradient,n))/3.14159265
         + max(dot(n,sun.dir),0)*sun.energy*0.281;
}

float cr_ambient_fraction(CrProbe p, CrSun sun)
{
    float4 total = float4(p.gradient[1],p.dc.g);
    float4 residual = total - float4(-0.4886025*sun.dir,0.2820948)*sun.energy.g;
    float energy = dot(residual,residual);
#ifdef pc
    if (!(energy > 0)) return 0;
#endif
    return min(energy/dot(total,total),1);
}
#endif
