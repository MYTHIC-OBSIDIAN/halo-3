#if defined(VERTEX_SHADER) && defined(pc)
#define FX_TEMPLATE_TRAIL
#include "../../decorators_fx/contrail_render.hlsl"
#endif
#ifdef PIXEL_SHADER
#define TPL_CONTRAIL
#include "ribbon.hlsli"
#endif
