#ifdef pc
float4 default_ps(float4 raster : SV_Position) : SV_Target0
#else
float4 default_ps(float2 raster : VPOS) : COLOR0
#endif
{
    // Diagnostic color for export-only draws.
    return float4(0.0, 1.0, 2.0, 3.0);
}
