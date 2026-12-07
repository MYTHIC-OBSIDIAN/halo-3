#ifndef HUD_TAP_RADIUS
#define HUD_TAP_RADIUS (2.0 / 9.0)
#endif

HudTarget default_ps(WidgetFragment f)
{
#if !defined(pc) || defined(HUD_PC_QUAD) || defined(SC_PORT_RETAIL)
    float4 meter;
    HUD_QUAD(meter, meterSample, f.uv, HUD_TAP_RADIUS)
#else
    float4 meter = meterSample(f.uv);
#endif
#ifndef HUD_CHAPTER_LINES
    meter = withHudOpacity(meter);
#endif
    return hudOutput(meter);
}
