#ifndef CR_DYNAMIC_SHADOW
#define CR_DYNAMIC_SHADOW
#ifdef pc
SC_BUFFER(18) cbuffer DynamicLightPS { float4 k_ps_constant_shadow_alpha; bool dynamic_light_shadowing; };
#else
bool dynamic_light_shadowing : register(b13);
float4 crGelTransform : register(c5);
float cr_shadow_tap(float3 coord,float x,float y)
{
    float4 depth;
    asm { tfetch2D depth,coord,sc_shadow_depth_map_1,MagFilter=point,MinFilter=point,OffsetX=x,OffsetY=y };
    return step(coord.z,depth.x);
}
#endif

float cr_shadow_filter(float3 uvz)
{
    float sum = 0;
#if defined(pc) && defined(SC_PORT_RETAIL) && CR_PASS == 17
    uint width, height;
    CR_T(shadow_depth_map_1).GetDimensions(width, height);
    float2 dimensions = float2(width, height);
    // Match the cinematic box filter's subtexel bias and sample each depth at its texel center.
    float2 texel = uvz.xy * dimensions + (3.0f / 2048.0f - 0.5f);
    float2 origin = floor(texel) - 0.5f;
    float2 weight = frac(texel);
    [unroll] for (int y = 0; y < 4; ++y)
    [unroll] for (int x = 0; x < 4; ++x)
    {
        float wx = x == 0 ? 1 - weight.x : x == 3 ? weight.x : 1;
        float wy = y == 0 ? 1 - weight.y : y == 3 ? weight.y : 1;
        float2 uv = (origin + float2(x, y)) / dimensions;
        sum += wx * wy * CR_T(shadow_depth_map_1).SampleCmpLevelZero(CR_S(shadow_depth_map_1), uv, uvz.z);
    }
    return sum / 9;
#elif defined(pc)
#if (CR_PASS == 9 || CR_PASS == 11)
    const int size = 2;
#else
    const int size = 4;
#endif
    [unroll] for (int y=0;y<size;++y)
    [unroll] for (int x=0;x<size;++x)
    {
        if (size==4 && (x==0 || x==3) && (y==0 || y==3)) continue;
        float2 offset = (float2(x,y)-(size-1)*0.5)/512;
        sum += CR_T(shadow_depth_map_1).SampleCmp(CR_S(shadow_depth_map_1),uvz.xy+offset,uvz.z);
    }
    return sum/(size==2 ? 4 : 12);
#elif (CR_PASS == 9 || CR_PASS == 11)
    [unroll] for (int y=-1;y<=1;++y)
    [unroll] for (int x=-1;x<=1;++x)
        sum += cr_shadow_tap(uvz,x,y);
    return sum/9;
#else
    float2 weights;
    asm { getWeights2D weights.xy,uvz.xy,sc_shadow_depth_map_1,MagFilter=linear,MinFilter=linear };
    [unroll] for (int y=0;y<4;++y)
    [unroll] for (int x=0;x<4;++x)
    {
        float wx = x==0 ? 1-weights.x : x==3 ? weights.x : 1;
        float wy = y==0 ? 1-weights.y : y==3 ? weights.y : 1;
        sum += wx*wy*cr_shadow_tap(uvz,x-1.5,y-1.5);
    }
    return sum/9;
#endif
}
#endif
