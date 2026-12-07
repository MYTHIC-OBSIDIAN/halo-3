#if WT_PASS == 1
#include "terrain_albedo_registers.hlsli"
#elif WT_PASS == 3 || WT_PASS == 4 || WT_PASS == 5 || WT_PRT
#include "terrain_static_registers.hlsli"
#elif WT_PASS == 9 || WT_PASS == 17
#include "terrain_dynamic_registers.hlsli"
#endif
