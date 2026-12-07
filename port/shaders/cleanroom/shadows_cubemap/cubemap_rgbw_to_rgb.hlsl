//@generate screen
//@stages vs ps
#include "cube_face.hlsli"

#ifdef PIXEL_SHADER
float3 expand_hdr(float4 stored)
{
    if (HDR_gamma2)
        stored.rgb *= stored.rgb;
    return stored.rgb * g_exposure.y;
}

float4 default_ps(CrScreenIn fragment) : SV_Target
{
    float3 ray = face_ray(fragment.uv);
    float4 stored = param * sample_face(ray);
    return float4(expand_hdr(stored), 0);
}
#endif
