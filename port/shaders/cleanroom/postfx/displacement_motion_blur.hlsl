//@generate screen
//@stages vs ps
#define PF_CUSTOM_VS
#include "displacement_common.hlsli"

struct VelocityPixel
{
    float4 position : PF_POSITION;
    float4 uvClip : TEXCOORD0;
};

VelocityPixel default_vs(QuadVertex vertex)
{
    VelocityPixel pixel;
    pixel.position = float4(vertex.xy, 1, 1);
    pixel.uvClip = float4(vertex.uv, vertex.xy);
    return pixel;
}

#ifdef PIXEL_SHADER
PF_TEXTURE(distortion_depth_buffer, 3);
#ifdef pc
PF_BUFFER(DisplacementMotionBlurPS, 21)
{
    PF_PADDED(int, int3, ps_displacement_num_taps);
    float4 ps_displacement_misc_values, ps_displacement_blur_max_and_scale, ps_displacement_crosshair_center;
    bool ps_displacement_do_distortion;
};
#else
#define ps_displacement_num_taps num_taps
#define ps_displacement_do_distortion do_distortion
#define ps_displacement_misc_values misc_values
#define ps_displacement_blur_max_and_scale blur_max_and_scale
#define ps_displacement_crosshair_center crosshair_center
int ps_displacement_num_taps : register(i2);
bool ps_displacement_do_distortion : register(b2);
float4 ps_displacement_misc_values : register(c172);
float4 ps_displacement_blur_max_and_scale : register(c173);
float4 ps_displacement_crosshair_center : register(c174);
#endif

float4 default_ps(VelocityPixel pixel PF_RASTER_ARG) : PF_TARGET
{
#ifdef pc
    float depth = LocalTexture_distortion_depth_buffer.Load(int3(pixel.position.xy, 0)).r;
#else
    float4 sampleDepth;
    asm {
        tfetch2D sampleDepth, raster, distortion_depth_buffer, UnnormalizedTextureCoords=true, MagFilter=point, MinFilter=point, MipFilter=point, AnisoFilter=disabled
    };
    float depth = sampleDepth.r;
#endif
    float4 world = mul(float4(pixel.uvClip.zw, depth, 1.0), transpose(ps_displacement_screen_to_world));
    float4 last = mul(world, transpose(ps_displacement_previous_view_projection));

    float2 previous = last.xy / last.w;
    float2 limit = ps_displacement_blur_max_and_scale.xy;
    float2 gain = ps_displacement_blur_max_and_scale.zw;
    float2 aim = pixel.uvClip.zw - ps_displacement_crosshair_center.xy;
    float strength = min(1.0, dot(aim, aim) * ps_displacement_misc_values.w);
    float2 velocity = (pixel.uvClip.zw - previous) * gain;

#ifdef SC_PORT_RETAIL
    float2 uv = (floor(pixel.position.xy) + 0.5) * ps_displacement_screen_constants.xy;
#elif defined(pc)
    float2 uv = pixel.uvClip.xy;
#else
    float2 uv = (raster + 0.5) * ps_displacement_screen_constants.xy;
#endif
    if (ps_displacement_do_distortion)
        uv += (2 * ps_displacement_screen_constants.zw * distortionVector(pixel.uvClip.xy)) * 0.5;

    float inverseCount = 1.0 / ps_displacement_misc_values.x;
    float2 stride = inverseCount * max(min(velocity, limit), -limit);
    float4 center = PF_READ(ldr_buffer, PF_FRAME_UV(uv));
    float amount = (1 - center.a) * strength;
    float4 sum = 0;
    if (amount > 0.01)
    {
        for (int i = 0; i < ps_displacement_num_taps; ++i)
        {
            uv += stride;
            float4 sampleColor = PF_LEVEL(ldr_buffer, PF_FRAME_UV(uv));
            float visibility = 1 - sampleColor.a;
            sum += float4(sampleColor.rgb * visibility, visibility);
        }
    }
#ifdef pc
    if (sum.a > 0)
#endif
        sum.rgb /= sum.a;
    return float4(lerp(center.rgb, sum.rgb, amount * sum.a * inverseCount), 0);
}
#endif
