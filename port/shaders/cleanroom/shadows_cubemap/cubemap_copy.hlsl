//@generate screen
//@stages vs ps
#include "cube_face.hlsli"

#ifdef PIXEL_SHADER
float4 default_ps(CrScreenIn fragment) : SV_Target
{
    float3 ray = face_ray(fragment.uv);
    return param * sample_face(ray);
}
#endif
