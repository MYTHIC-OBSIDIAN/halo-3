// Cleanroom 2D separable cubic filter helpers (B-spline & bicubic).
#ifndef CLEANROOM_FILTER_HLSLI
#define CLEANROOM_FILTER_HLSLI

float4 cr_bspline_weights(float4 d)
{
    float4 w;
    w.yz = (4.0f + (-6.0f + 3.0f * d.yz) * d.yz * d.yz) / 6.0f;
    float2 t = 2.0f - d.xw;
    w.xw = (t * t * t) / 6.0f;
    return w;
}

float4 cr_bicubic_weights(float4 d)
{
    static const float a = -0.75f;
    float4 w;
    w.yz = ((a + 2.0f) * d.yz - (a + 3.0f)) * d.yz * d.yz + 1.0f;
    w.xw = ((a * d.xw - 5.0f * a) * d.xw + 8.0f * a) * d.xw - 4.0f * a;
    return w;
}

#if defined(pc)
#define CR_DEFINE_FILTER_4X4(fn_name, tex_var, smp_var, weight_fn) \
float4 fn_name(float2 uv) \
{ \
    uint w, h; \
    tex_var.GetDimensions(w, h); \
    float2 f = frac(uv * float2(w, h)); \
    float4 wx = weight_fn(float4(1.0f + f.x, f.x, 1.0f - f.x, 2.0f - f.x)); \
    float4 rows[4]; \
    [unroll] \
    for (int r = 0; r < 4; ++r) \
    { \
        int dy = r - 2; \
        float4 t0 = tex_var.Sample(smp_var, uv, int2(-2, dy)); \
        float4 t1 = tex_var.Sample(smp_var, uv, int2(-1, dy)); \
        float4 t2 = tex_var.Sample(smp_var, uv, int2( 0, dy)); \
        float4 t3 = tex_var.Sample(smp_var, uv, int2( 1, dy)); \
        rows[r] = wx.x * t0 + wx.y * t1 + wx.z * t2 + wx.w * t3; \
    } \
    float4 wy = weight_fn(float4(1.0f + f.y, f.y, 1.0f - f.y, 2.0f - f.y)); \
    return wy.x * rows[0] + wy.y * rows[1] + wy.z * rows[2] + wy.w * rows[3]; \
}
#else
#define CR_DEFINE_FILTER_4X4(fn_name, smp_var, _unused, weight_fn) \
float4 fn_name(float2 uv) \
{ \
    float4 f; \
    asm { \
        getWeights2D f, uv, smp_var \
    }; \
    float4 wx = weight_fn(float4(1.0f + f.x, f.x, 1.0f - f.x, 2.0f - f.x)); \
    float4 rows[4]; \
    for (int r = 0; r < 4; ++r) \
    { \
        float dy = r - 1.5f; \
        float4 t0, t1, t2, t3; \
        asm { \
            tfetch2D t0, uv, smp_var, MinFilter = point, MagFilter = point, OffsetX = -1.5, OffsetY = dy \
            tfetch2D t1, uv, smp_var, MinFilter = point, MagFilter = point, OffsetX = -0.5, OffsetY = dy \
            tfetch2D t2, uv, smp_var, MinFilter = point, MagFilter = point, OffsetX =  0.5, OffsetY = dy \
            tfetch2D t3, uv, smp_var, MinFilter = point, MagFilter = point, OffsetX =  1.5, OffsetY = dy \
        }; \
        rows[r] = wx.x * t0 + wx.y * t1 + wx.z * t2 + wx.w * t3; \
    } \
    float4 wy = weight_fn(float4(1.0f + f.y, f.y, 1.0f - f.y, 2.0f - f.y)); \
    return wy.x * rows[0] + wy.y * rows[1] + wy.z * rows[2] + wy.w * rows[3]; \
}
#endif

#endif // CLEANROOM_FILTER_HLSLI
