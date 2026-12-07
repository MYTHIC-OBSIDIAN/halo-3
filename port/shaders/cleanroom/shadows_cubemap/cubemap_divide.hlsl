//@generate screen
//@stages vs ps
#include "cube_face.hlsli"

#ifdef PIXEL_SHADER
DECL_CUBE(divide_sampler, 1);

float4 default_ps(CrScreenIn fragment) : SV_Target
{
    float3 dir = unit_cube_coords(fragment.uv);
    float4 numerator = READ_CUBE(source_sampler, dir);
    float4 divisor = READ_CUBE(divide_sampler, dir);
#ifdef pc
    divisor = max(divisor, 6e-6);
#else
    divisor = max(6e-6, divisor);
#endif
    float4 ratio = numerator / divisor;
    return (isnan(ratio) || isinf(ratio) ? 0 : ratio) * param;
}
#endif
