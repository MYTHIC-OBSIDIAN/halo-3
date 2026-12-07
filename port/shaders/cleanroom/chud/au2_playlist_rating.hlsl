//@generate screen
//@stages vs ps
#define HUD_VERTEX_COLOR
#include "screen.hlsli"
#ifdef PIXEL_SHADER
#include "postprocess.hlsli"
HUD_BLOCK(AU2PlaylistRatingPS, 15)
    HUD_FIELD(float4, uv_coords, c100)
HUD_END

HUD_TEXTURE(source_sampler, 0);

float neighborAlpha(float2 uv, int dx, int dy)
{
#ifdef pc
    int2 offset = int2(dx, dy);
    [branch]
    if (viewportFlag0)
        return HUD_READ(source_sampler, mappedUV(uv + offset * ps_global_render_pixel_size)).a;
    return LocalTexture_source_sampler.Sample(LocalSampler_source_sampler, uv, offset).a;
#else
    float4 texel;
    asm { tfetch2D texel, uv, source_sampler, OffsetX=dx, OffsetY=dy };
    return texel.a;
#endif
}

float4 default_ps(HudScreen f) : SV_Target
{
    float2 p = f.uv;
    float mid = HUD_VIEW_READ(source_sampler, 0, p).a;
    float left = neighborAlpha(p, -1, 0);
    float right = neighborAlpha(p, 1, 0);
    float up = neighborAlpha(p, 0, -1);
    float down = neighborAlpha(p, 0, 1);
    if (p.x < uv_coords.x) left = mid;
    if (p.x > uv_coords.z) right = mid;
    if (p.y < uv_coords.y) up = mid;
    if (p.y > uv_coords.w) down = mid;
    float coverage = (mid + left + right + up + down) / 5;
    return float4(0.8, 0.8, 0.8, coverage) * f.color * ps_postprocess_scale;
}
#endif
