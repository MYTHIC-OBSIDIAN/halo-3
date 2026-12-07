//@generate screen
//@stages vs ps
#define PF_CUSTOM_VS
#include "postfx.hlsli"

struct EdgePixel
{
    float4 position : PF_POSITION;
    float2 center : TEXCOORD0;
    float4 horizontal : TEXCOORD1;
    float4 vertical : TEXCOORD2;
    float4 descending : TEXCOORD3;
    float4 ascending : TEXCOORD4;
};

#ifdef VERTEX_SHADER
#ifdef pc
PF_BUFFER(FXAAVS, 1) { float4 TEXEL_SIZE; };
#else
float4 TEXEL_SIZE : register(c240);
#endif

EdgePixel default_vs(QuadVertex vertex)
{
    EdgePixel pixel;
    float2 dx = float2(TEXEL_SIZE.x, 0);
    pixel.position = float4(vertex.xy, 0.5, 1);
    pixel.center = vertex.uv;
    pixel.horizontal.xy = vertex.uv - dx;
    pixel.horizontal.zw = vertex.uv + dx;
    float2 dy = float2(0, TEXEL_SIZE.y);
    pixel.vertical.xy = vertex.uv - dy;
    pixel.vertical.zw = vertex.uv + dy;
    pixel.descending = float4(pixel.horizontal.x, pixel.vertical.y, pixel.horizontal.z, pixel.vertical.w);
    pixel.ascending = pixel.descending.xwzy;
    return pixel;
}
#endif

#ifdef PIXEL_SHADER
#define PF_POST_SLOT 15
#include "postprocess_constants.hlsli"
PF_TEXTURE(source_sampler, 0);

float4 aaSample(float2 uv)
{
#ifdef pc
    uv = pf_view_uv(uv);
#endif
    return PF_LEVEL(source_sampler, uv);
}

float neighborLuma(float2 uv, int2 delta)
{
#ifdef pc
    return aaSample(uv + delta * ps_global_render_pixel_size).a;
#else
    return aaSample(uv + delta * ps_postprocess_pixel_size.xy).a;
#endif
}

// Preset 12 tests four distances in each direction and extrapolates the
// final endpoint by twelve texels if the last probe is still on the edge.
float2 spanEnd(float2 start, float2 stepUV, bool horizontal, float middle, float threshold)
{
    const float increments[4] = { 1.5, 2, 4, 12 };
    float2 at = start + stepUV;
    float residual = 0;
    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        residual = aaSample(at).a - middle;
        if (abs(residual) >= threshold)
            break;
        at += increments[i] * stepUV;
    }
    return float2(horizontal ? at.x : at.y, residual);
}

float4 default_ps(EdgePixel pixel) : PF_TARGET
{
    float2 uv = pixel.center;
    float4 center = aaSample(uv);
#ifdef pc
    float4 seQuad = LocalTexture_source_sampler.GatherAlpha(LocalSampler_source_sampler, pf_view_uv(uv));
    float4 nwQuad = LocalTexture_source_sampler.GatherAlpha(LocalSampler_source_sampler, pf_view_uv(uv - ps_global_render_pixel_size));
    float s = seQuad.x, e = seQuad.z, n = nwQuad.z, w = nwQuad.x;
#else
    float s = neighborLuma(uv, int2(0, 1)), e = neighborLuma(uv, int2(1, 0));
    float n = neighborLuma(uv, int2(0, -1)), w = neighborLuma(uv, int2(-1, 0));
#endif
    float m = center.a;
    float highest = max(max(n, w), max(e, max(s, m)));
    float lowest = min(min(n, w), min(e, min(s, m)));
    float range = highest - lowest;
    if (range < max(0.0833, 0.166 * highest))
        return center;

#ifdef pc
    float nw = nwQuad.w, se = seQuad.y;
#else
    float nw = neighborLuma(uv, int2(-1, -1)), se = neighborLuma(uv, int2(1, 1));
#endif
    float ne = neighborLuma(uv, int2(1, -1)), sw = neighborLuma(uv, int2(-1, 1));
    float ns = n + s, we = w + e;
    float left = nw + sw, right = ne + se;
    float across = abs(left - 2 * w) + (2 * abs(ns - 2 * m) + abs(right - 2 * e));
    float down = abs((sw + se) - 2 * s) + (2 * abs(we - 2 * m) + abs((nw + ne) - 2 * n));
    bool horizontal = across >= down;

    float low = horizontal ? n : w;
    float high = horizontal ? s : e;
    float2 grad = abs(float2(low, high) - m);
    bool lowSide = grad.x >= grad.y;
    float midpoint = ((lowSide ? low : high) + m) * 0.5;
    float limit = max(grad.x, grad.y) * 0.25;
    float2 size = ps_postprocess_pixel_size.xy;
    float2 normal = horizontal ? float2(0, size.y) : float2(size.x, 0);
    if (lowSide)
        normal = -normal;
    float2 tangent = horizontal ? float2(size.x, 0) : float2(0, size.y);
    float2 edge = uv + 0.5 * normal;
    float2 a = spanEnd(edge, -tangent, horizontal, midpoint, limit);
    float2 b = spanEnd(edge, tangent, horizontal, midpoint, limit);

    float coordinate = horizontal ? uv.x : uv.y;
    float2 widths = float2(coordinate - a.x, b.x - coordinate);
    float residual = widths.x < widths.y ? a.y : b.y;
    float coverage = (residual < 0) != (m - midpoint < 0)
                   ? 0.5 + min(widths.x, widths.y) * (-1.0 / (widths.y + widths.x)) : 0;
    float average = (2 * (ns + we) + (left + right)) * (1.0 / 12);
    float subpixel = saturate(abs(average - m) * (1.0 / range));
    subpixel = (3 - 2 * subpixel) * (subpixel * subpixel);
    float shift = max(coverage, (subpixel * subpixel) * 0.25);
    return float4(aaSample(uv + shift * normal).rgb, m);
}
#endif
