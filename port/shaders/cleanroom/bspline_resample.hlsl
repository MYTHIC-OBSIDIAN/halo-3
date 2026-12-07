// Cleanroom implementation of bspline_resample pixel shader.
//@generate screen
#ifdef VERTEX_SHADER
#include "screen_vertex.hlsli"
#else
#include "cleanroom_abi.hlsli"
#include "cleanroom_filter.hlsli"

#if defined(pc)
cbuffer BSplineResamplePS
{
    float4 surface_sampler_xform;
};
CR_DECL_SAMPLER_2D(surface_sampler, 0);
CR_DEFINE_FILTER_4X4(cr_sample_bspline, LocalTexture_surface_sampler, LocalSampler_surface_sampler, cr_bspline_weights)
#else
float4 surface_sampler_xform : register(c3);
sampler2D cr_surf            : register(s0);
CR_DEFINE_FILTER_4X4(cr_sample_bspline, cr_surf, cr_surf, cr_bspline_weights)
#endif

float4 default_ps(CrScreenIn input) : SV_Target
{
    return cr_sample_bspline(cr_xform_uv(input.uv, surface_sampler_xform));
}
#endif
