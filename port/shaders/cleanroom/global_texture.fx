// Resource aggregates constructed by the shaderpack material wrapper.
#ifndef SMALL_GLOBAL_TEXTURE_FX
#define SMALL_GLOBAL_TEXTURE_FX
struct texture_sampler_2d { SamplerState s; Texture2D<float4> t; };
struct texture_sampler_cube { SamplerState s; TextureCube<float4> t; };
struct texture_sampler_3d { SamplerState s; Texture3D<float4> t; };
struct texture_sampler_2d_array { SamplerState s; Texture2DArray<float4> t; };
struct texture_sampler_comparison_2d { SamplerComparisonState s; Texture2D<float4> t; };
#endif
