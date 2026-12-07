#if defined(VERTEX_SHADER) && defined(pc)
#define FX_BEAM
#include "profile_vertex.hlsli"
#endif
#ifdef PIXEL_SHADER
#include "ribbon.hlsli"
#endif
