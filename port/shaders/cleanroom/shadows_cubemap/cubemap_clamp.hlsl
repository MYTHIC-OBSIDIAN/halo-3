//@generate screen
//@stages vs ps
#include "cube_face.hlsli"

#ifdef PIXEL_SHADER
float4 default_ps(CrScreenIn fragment) : SV_Target
{
#ifdef pc
    float4 value = sample_face(unit_ray(fragment.uv));
#else
    float4 value = READ_CUBE(source_sampler, unit_cube_coords(fragment.uv));
#endif
    bool4 reject = isnan(value) || any(value < 0);
    float4 bounded = isinf(value) ? param : min(value, param);
    return reject ? 0 : bounded;
}
#endif
