// port/sdk/d3d/aa_post.hlsl: Pre-HUD post-tonemap anti-aliasing (FXAA 3.11 Quality and SMAA 1x).
// Runs on the finished 3D scene render target right after screen_postprocess_render_view and before
// HUD/UI/text rendering so 3D edges are smoothed while HD fonts, reticles, and menus stay razor-sharp.
//
// Edge detection operates in perceptual gamma space (sqrt(reinhard(rgb))) so it behaves identically on
// Halo 3's linear-light R16G16B16A16_SFLOAT 7e3 target and R8G8B8A8_UNORM targets, while blending the
// original float4 color values to preserve HDR range and alpha.
//
// All fetches are clamped inside rect = (x0, y0, width, height) so split-screen viewports never bleed.

#include "helper_binding.hlsli"

#ifndef AA_DST_FORMAT
#define AA_DST_FORMAT "rgba16f"
#endif

// Perceptual luma from linear/HDR color (Reinhard-compressed + gamma 2.0 approximation)
float perceptual_luma(float3 rgb)
{
    float3 c = max(rgb, 0.0f);
    // Gentle shoulder above 1.0 so bright HDR highlights don't blow out edge contrast
    c = c / (1.0f + c * 0.25f);
    float l = dot(c, float3(0.299f, 0.587f, 0.114f));
    return sqrt(max(l, 0.0f));
}

int2 clamp_rect(int2 p, int4 r)
{
    return clamp(p, r.xy, r.xy + r.zw - int2(1, 1));
}

// ============================================================================
// FXAA 3.11 Quality (1-pass compute shader)
// ============================================================================
#ifdef AA_PASS_FXAA

XE_VK([[vk::binding(0, 0)]]) Texture2D<float4> source : register(t0);
XE_VK([[vk::binding(1, 0)]] [[vk::image_format(AA_DST_FORMAT)]]) RWTexture2D<float4> destination : register(u0);
XE_VK([[vk::binding(2, 0)]]) cbuffer parameters : register(b0)
{
    int4 rect; // x0, y0, width, height
};

float4 fetch_clamped(int2 p)
{
    return source.Load(int3(clamp_rect(p, rect), 0));
}

float4 sample_bilinear_clamped(float2 p)
{
    float2 f = floor(p);
    float2 w = p - f;
    int2 p0 = int2(f);
    float4 c00 = fetch_clamped(p0);
    float4 c10 = fetch_clamped(p0 + int2(1, 0));
    float4 c01 = fetch_clamped(p0 + int2(0, 1));
    float4 c11 = fetch_clamped(p0 + int2(1, 1));
    return lerp(lerp(c00, c10, w.x), lerp(c01, c11, w.x), w.y);
}

[RootSignature(XE_HELPER_ROOT_SIGNATURE)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    if (id.x >= (uint)rect.z || id.y >= (uint)rect.w)
        return;

    const int2 at = rect.xy + int2(id.xy);
    const float4 rgbaM = fetch_clamped(at);
    const float lumaM = perceptual_luma(rgbaM.rgb);
    const float lumaN = perceptual_luma(fetch_clamped(at + int2(0, -1)).rgb);
    const float lumaS = perceptual_luma(fetch_clamped(at + int2(0, 1)).rgb);
    const float lumaW = perceptual_luma(fetch_clamped(at + int2(-1, 0)).rgb);
    const float lumaE = perceptual_luma(fetch_clamped(at + int2(1, 0)).rgb);

    const float rangeMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
    const float rangeMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
    const float range = rangeMax - rangeMin;

    if (range < max(0.0312f, rangeMax * 0.125f))
    {
        destination[at] = rgbaM;
        return;
    }

    const float lumaNW = perceptual_luma(fetch_clamped(at + int2(-1, -1)).rgb);
    const float lumaNE = perceptual_luma(fetch_clamped(at + int2(1, -1)).rgb);
    const float lumaSW = perceptual_luma(fetch_clamped(at + int2(-1, 1)).rgb);
    const float lumaSE = perceptual_luma(fetch_clamped(at + int2(1, 1)).rgb);

    const float lumaNS = lumaN + lumaS;
    const float lumaWE = lumaW + lumaE;
    const float lumaCornersN = lumaNW + lumaNE;
    const float lumaCornersS = lumaSW + lumaSE;
    const float lumaCornersW = lumaNW + lumaSW;
    const float lumaCornersE = lumaNE + lumaSE;

    const float edgeHorz =
        abs(-2.0f * lumaW + lumaCornersW) +
        abs(-2.0f * lumaM + lumaNS) * 2.0f +
        abs(-2.0f * lumaE + lumaCornersE);
    const float edgeVert =
        abs(-2.0f * lumaN + lumaCornersN) +
        abs(-2.0f * lumaM + lumaWE) * 2.0f +
        abs(-2.0f * lumaS + lumaCornersS);
    const bool isHorz = (edgeHorz >= edgeVert);

    float luma1 = isHorz ? lumaN : lumaW;
    float luma2 = isHorz ? lumaS : lumaE;
    const float grad1 = abs(luma1 - lumaM);
    const float grad2 = abs(luma2 - lumaM);
    const bool is1Steepest = (grad1 >= grad2);
    const float gradScaled = 0.25f * max(grad1, grad2);

    float stepLength = is1Steepest ? -1.0f : 1.0f;
    float lumaLocalAvg = 0.5f * ((is1Steepest ? luma1 : luma2) + lumaM);

    float2 currentPos = float2(at);
    if (isHorz)
        currentPos.y += stepLength * 0.5f;
    else
        currentPos.x += stepLength * 0.5f;

    const float2 offset = isHorz ? float2(1.0f, 0.0f) : float2(0.0f, 1.0f);
    float2 pos1 = currentPos - offset;
    float2 pos2 = currentPos + offset;

    float lumaEnd1 = perceptual_luma(sample_bilinear_clamped(pos1).rgb) - lumaLocalAvg;
    float lumaEnd2 = perceptual_luma(sample_bilinear_clamped(pos2).rgb) - lumaLocalAvg;
    bool reached1 = abs(lumaEnd1) >= gradScaled;
    bool reached2 = abs(lumaEnd2) >= gradScaled;
    bool reachedBoth = reached1 && reached2;

    if (!reached1) pos1 -= offset;
    if (!reached2) pos2 += offset;

    static const float k_steps[10] = { 1.0f, 1.0f, 1.0f, 1.0f, 1.5f, 2.0f, 2.0f, 2.0f, 2.0f, 4.0f };
    if (!reachedBoth)
    {
        [unroll]
        for (int i = 0; i < 10; i++)
        {
            if (!reached1)
                lumaEnd1 = perceptual_luma(sample_bilinear_clamped(pos1).rgb) - lumaLocalAvg;
            if (!reached2)
                lumaEnd2 = perceptual_luma(sample_bilinear_clamped(pos2).rgb) - lumaLocalAvg;
            reached1 = abs(lumaEnd1) >= gradScaled;
            reached2 = abs(lumaEnd2) >= gradScaled;
            reachedBoth = reached1 && reached2;
            if (!reached1) pos1 -= offset * k_steps[i];
            if (!reached2) pos2 += offset * k_steps[i];
            if (reachedBoth) break;
        }
    }

    const float dist1 = isHorz ? (float(at.x) - pos1.x) : (float(at.y) - pos1.y);
    const float dist2 = isHorz ? (pos2.x - float(at.x)) : (pos2.y - float(at.y));
    const bool isDir1 = dist1 < dist2;
    const float distMin = min(dist1, dist2);
    const float edgeThickness = dist1 + dist2;
    const float pixelOffset = -distMin / max(edgeThickness, 1e-4f) + 0.5f;

    const bool isLumaMSmaller = lumaM < lumaLocalAvg;
    const bool correctVariation = ((isDir1 ? lumaEnd1 : lumaEnd2) < 0.0f) != isLumaMSmaller;
    float finalOffset = correctVariation ? pixelOffset : 0.0f;

    // Subpixel aliasing (moderate 0.75 cap to keep texture crispness)
    const float lumaAvg = (1.0f / 12.0f) * (2.0f * (lumaNS + lumaWE) + lumaCornersW + lumaCornersE);
    const float subpix1 = saturate(abs(lumaAvg - lumaM) / range);
    const float subpix2 = (-2.0f * subpix1 + 3.0f) * subpix1 * subpix1;
    const float subpixOffset = subpix2 * subpix2 * 0.75f;
    finalOffset = max(finalOffset, subpixOffset);

    float2 finalPos = float2(at);
    if (isHorz)
        finalPos.y += finalOffset * stepLength;
    else
        finalPos.x += finalOffset * stepLength;

    float4 result = sample_bilinear_clamped(finalPos);
    destination[at] = float4(result.rgb, rgbaM.a);
}

#endif // AA_PASS_FXAA

// ============================================================================
// SMAA 1x Pass 1: Perceptual Luma Edge Detection with Local Contrast Adaptation
// ============================================================================
#ifdef AA_PASS_SMAA_EDGE

XE_VK([[vk::binding(0, 0)]]) Texture2D<float4> source : register(t0);
XE_VK([[vk::binding(1, 0)]] [[vk::image_format("rgba8")]]) RWTexture2D<float4> destination : register(u0);
XE_VK([[vk::binding(2, 0)]]) cbuffer parameters : register(b0)
{
    int4 rect; // x0, y0, width, height
};

float luma_at(int2 p)
{
    return perceptual_luma(source.Load(int3(clamp_rect(p, rect), 0)).rgb);
}

[RootSignature(XE_HELPER_ROOT_SIGNATURE)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    if (id.x >= (uint)rect.z || id.y >= (uint)rect.w)
        return;

    const int2 at = rect.xy + int2(id.xy);
    const float k_threshold = 0.08f; // SMAA High preset threshold
    const float k_local_contrast_adaptation = 2.0f;

    const float L = luma_at(at);
    const float Lleft = luma_at(at + int2(-1, 0));
    const float Ltop = luma_at(at + int2(0, -1));

    float2 delta;
    delta.x = abs(L - Lleft); // vertical edge on left border
    delta.y = abs(L - Ltop);  // horizontal edge on top border

    float2 edges = step(float2(k_threshold, k_threshold), delta);
    if (dot(edges, float2(1.0f, 1.0f)) == 0.0f)
    {
        destination[at] = float4(0.0f, 0.0f, 0.0f, 0.0f);
        return;
    }

    const float Lright = luma_at(at + int2(1, 0));
    const float Lbottom = luma_at(at + int2(0, 1));
    const float Lleftleft = luma_at(at + int2(-2, 0));
    const float Ltoptop = luma_at(at + int2(0, -2));

    float maxDelta = max(delta.x, delta.y);
    maxDelta = max(maxDelta, abs(L - Lright));
    maxDelta = max(maxDelta, abs(L - Lbottom));
    maxDelta = max(maxDelta, abs(Lleft - Lleftleft));
    maxDelta = max(maxDelta, abs(Ltop - Ltoptop));

    edges *= step(maxDelta, k_local_contrast_adaptation * delta);
    destination[at] = float4(edges.x, edges.y, 0.0f, 0.0f);
}

#endif // AA_PASS_SMAA_EDGE

// ============================================================================
// SMAA 1x Pass 2: Analytical Blending Weight Calculation (L / Z / U patterns)
// ============================================================================
#ifdef AA_PASS_SMAA_WEIGHT

XE_VK([[vk::binding(0, 0)]]) Texture2D<float4> edgesTex : register(t0);
XE_VK([[vk::binding(1, 0)]] [[vk::image_format("rgba8")]]) RWTexture2D<float4> destination : register(u0);
XE_VK([[vk::binding(2, 0)]]) cbuffer parameters : register(b0)
{
    int4 rect; // x0, y0, width, height
};

float2 edge_at(int2 p)
{
    if (p.x < rect.x || p.y < rect.y || p.x >= rect.x + rect.z || p.y >= rect.y + rect.w)
        return float2(0.0f, 0.0f);
    return edgesTex.Load(int3(p, 0)).rg;
}

// Analytical SMAA trapezoidal crossing-edge area for a line of length (d1 + d2 + 1)
// with crossing indicators (e1, e2) in {0, 1, 2, 3}:
//   bit 0 = crossing edge on negative side (up for horizontal, left for vertical)
//   bit 1 = crossing edge on positive side (down for horizontal, right for vertical)
// Returns (weight_neg, weight_pos) in [0, 0.5].
float2 smaa_area(float d1, float d2, int e1, int e2)
{
    const float total = d1 + d2 + 1.0f;
    // Signed crossing offsets: -0.5 for neg side, +0.5 for pos side, 0 for none/both
    const float s1 = (e1 == 1) ? -0.5f : ((e1 == 2) ? 0.5f : 0.0f);
    const float s2 = (e2 == 1) ? -0.5f : ((e2 == 2) ? 0.5f : 0.0f);

    if (s1 == 0.0f && s2 == 0.0f)
        return float2(0.0f, 0.0f);

    // Line height at left and right of this pixel (center at x = d1 + 0.5)
    float yA = lerp(s1, s2, d1 / total);
    float yB = lerp(s1, s2, (d1 + 1.0f) / total);

    // Same-side U-shape (both endpoints bend in same direction): keep gentle
    if (s1 * s2 > 0.0f)
    {
        float dist = min(d1, d2);
        float halfLen = 0.5f * total;
        float h = 0.5f * saturate(1.0f - (dist + 0.5f) / max(halfLen, 1.0f));
        return (s1 < 0.0f) ? float2(h, 0.0f) : float2(0.0f, h);
    }

    // Z-shape or L-shape: compute exact trapezoidal area on negative and positive sides
    if (yA * yB >= 0.0f)
    {
        float area = 0.5f * (abs(yA) + abs(yB));
        return (yA + yB < 0.0f) ? float2(area, 0.0f) : float2(0.0f, area);
    }
    else
    {
        // Zero crossing inside this pixel
        float t = abs(yA) / (abs(yA) + abs(yB));
        float areaA = 0.5f * abs(yA) * t;
        float areaB = 0.5f * abs(yB) * (1.0f - t);
        return (yA < 0.0f) ? float2(areaA, areaB) : float2(areaB, areaA);
    }
}

[RootSignature(XE_HELPER_ROOT_SIGNATURE)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    if (id.x >= (uint)rect.z || id.y >= (uint)rect.w)
        return;

    const int2 at = rect.xy + int2(id.xy);
    const float2 e = edge_at(at);
    float4 weights = float4(0.0f, 0.0f, 0.0f, 0.0f);
    const int k_max_steps = 16;

    // Horizontal edge (top border of pixel): blend vertically (weights.r = top, weights.g = bottom)
    if (e.y > 0.5f)
    {
        int dLeft = 0;
        for (int i = 1; i <= k_max_steps; i++)
        {
            if (edge_at(at + int2(-i, 0)).y < 0.5f)
                break;
            dLeft = i;
        }
        int dRight = 0;
        for (int i = 1; i <= k_max_steps; i++)
        {
            if (edge_at(at + int2(i, 0)).y < 0.5f)
                break;
            dRight = i;
        }
        // Crossing vertical edges at the left and right ends of this horizontal run
        int eLeft = (edge_at(at + int2(-dLeft, -1)).x > 0.5f ? 1 : 0) |
                    (edge_at(at + int2(-dLeft,  0)).x > 0.5f ? 2 : 0);
        int eRight = (edge_at(at + int2(dRight + 1, -1)).x > 0.5f ? 1 : 0) |
                     (edge_at(at + int2(dRight + 1,  0)).x > 0.5f ? 2 : 0);

        float2 a = smaa_area((float)dLeft, (float)dRight, eLeft, eRight);
        // Corner rounding preservation (25% factor)
        if (dLeft == 0 && (eLeft & 1) != 0 && edge_at(at + int2(-1, -1)).y > 0.5f) a.x *= 0.25f;
        if (dLeft == 0 && (eLeft & 2) != 0 && edge_at(at + int2(-1,  1)).y > 0.5f) a.y *= 0.25f;
        if (dRight == 0 && (eRight & 1) != 0 && edge_at(at + int2(1, -1)).y > 0.5f) a.x *= 0.25f;
        if (dRight == 0 && (eRight & 2) != 0 && edge_at(at + int2(1,  1)).y > 0.5f) a.y *= 0.25f;
        weights.rg = a;
    }

    // Vertical edge (left border of pixel): blend horizontally (weights.b = left, weights.a = right)
    if (e.x > 0.5f)
    {
        int dUp = 0;
        for (int i = 1; i <= k_max_steps; i++)
        {
            if (edge_at(at + int2(0, -i)).x < 0.5f)
                break;
            dUp = i;
        }
        int dDown = 0;
        for (int i = 1; i <= k_max_steps; i++)
        {
            if (edge_at(at + int2(0, i)).x < 0.5f)
                break;
            dDown = i;
        }
        int eUp = (edge_at(at + int2(-1, -dUp)).y > 0.5f ? 1 : 0) |
                  (edge_at(at + int2( 0, -dUp)).y > 0.5f ? 2 : 0);
        int eDown = (edge_at(at + int2(-1, dDown + 1)).y > 0.5f ? 1 : 0) |
                    (edge_at(at + int2( 0, dDown + 1)).y > 0.5f ? 2 : 0);

        float2 a = smaa_area((float)dUp, (float)dDown, eUp, eDown);
        if (dUp == 0 && (eUp & 1) != 0 && edge_at(at + int2(-1, -1)).x > 0.5f) a.x *= 0.25f;
        if (dUp == 0 && (eUp & 2) != 0 && edge_at(at + int2( 1, -1)).x > 0.5f) a.y *= 0.25f;
        if (dDown == 0 && (eDown & 1) != 0 && edge_at(at + int2(-1, 1)).x > 0.5f) a.x *= 0.25f;
        if (dDown == 0 && (eDown & 2) != 0 && edge_at(at + int2( 1, 1)).x > 0.5f) a.y *= 0.25f;
        weights.ba = a;
    }

    destination[at] = weights;
}

#endif // AA_PASS_SMAA_WEIGHT

// ============================================================================
// SMAA 1x Pass 3: Neighborhood Blending
// ============================================================================
#ifdef AA_PASS_SMAA_BLEND

XE_VK([[vk::binding(0, 0)]]) Texture2D<float4> source : register(t0);
XE_VK([[vk::binding(1, 0)]]) Texture2D<float4> weightsTex : register(t1);
XE_VK([[vk::binding(2, 0)]] [[vk::image_format(AA_DST_FORMAT)]]) RWTexture2D<float4> destination : register(u0);
XE_VK([[vk::binding(3, 0)]]) cbuffer parameters : register(b0)
{
    int4 rect; // x0, y0, width, height
};

float4 color_at(int2 p)
{
    return source.Load(int3(clamp_rect(p, rect), 0));
}

float4 weight_at(int2 p)
{
    if (p.x < rect.x || p.y < rect.y || p.x >= rect.x + rect.z || p.y >= rect.y + rect.w)
        return float4(0.0f, 0.0f, 0.0f, 0.0f);
    return weightsTex.Load(int3(p, 0));
}

[RootSignature(XE_HELPER_ROOT_SIGNATURE)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    if (id.x >= (uint)rect.z || id.y >= (uint)rect.w)
        return;

    const int2 at = rect.xy + int2(id.xy);
    const float4 center = color_at(at);

    // Fetch blending weights for the 4 borders around this pixel:
    //   a.x = right border  (left weight of right neighbor)
    //   a.y = bottom border (top weight of bottom neighbor)
    //   a.z = top border    (bottom weight of this pixel)
    //   a.w = left border   (right weight of this pixel)
    const float4 wHere = weight_at(at);
    const float4 wRight = weight_at(at + int2(1, 0));
    const float4 wBottom = weight_at(at + int2(0, 1));

    float4 a;
    a.x = wRight.b;  // right
    a.y = wBottom.r; // bottom
    a.z = wHere.g;   // top
    a.w = wHere.a;   // left

    if (dot(a, float4(1.0f, 1.0f, 1.0f, 1.0f)) < 1e-5f)
    {
        destination[at] = center;
        return;
    }

    // Choose dominant blending axis (horizontal vs vertical)
    const bool horiz = max(a.x, a.w) > max(a.y, a.z);
    float2 blendWeights = horiz ? float2(a.x, a.w) : float2(a.y, a.z);
    blendWeights /= max(blendWeights.x + blendWeights.y, 1e-5f);

    float4 c1 = horiz ? lerp(center, color_at(at + int2(1, 0)), a.x)
                      : lerp(center, color_at(at + int2(0, 1)), a.y);
    float4 c2 = horiz ? lerp(center, color_at(at + int2(-1, 0)), a.w)
                      : lerp(center, color_at(at + int2(0, -1)), a.z);

    float4 blended = c1 * blendWeights.x + c2 * blendWeights.y;
    destination[at] = float4(blended.rgb, center.a);
}

#endif // AA_PASS_SMAA_BLEND
