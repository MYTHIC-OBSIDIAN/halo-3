#include "passes.hlsli"
#ifdef VERTEX_SHADER
#include "vertex.hlsli"
#elif CR_PASS == 11
#define SC_PASS_shadow_apply 11
#include "shadow_apply.hlsli"
#elif CR_PASS == 1 || CR_PASS == 2 || CR_PASS == 10 || CR_PASS == 12 || CR_PASS == 13 || CR_PASS == 14
// These pixel passes are shared with the cleanroom surface template.
#include "surface_passes.hlsli"
#else
#include "lighting_pixel.hlsli"
#endif
