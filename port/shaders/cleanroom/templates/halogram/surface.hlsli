static const float hgDetailGain = 4.59479f;

float2 hgCoordinates(float2 uv, float4 mapping)
{
#if category_misc == 3
    float s = sin(mapping.x), c = cos(mapping.x);
    float2 p = uv - mapping.zw;
    float2 coord;
    coord.x = mapping.y * (c * p.x - s * p.y);
    coord.y = mapping.y * (s * p.x + c * p.y);
    return coord + mapping.zw;
#else
    return uv * mapping.xy + mapping.zw;
#endif
}

#define HG_MAP(n,uv) HG_SAMPLE(n,hgCoordinates(uv,n##_xform))
#ifdef pc
float4 hgBiasedSample(HgImage map, float2 coord)
{
    return map.image.SampleBias(map.filter, coord, ps_global_mip_bias);
}
#define HG_DIFFUSE_MAP(n,uv) hgBiasedSample(n,hgCoordinates(uv,n##_xform))
#else
#define HG_DIFFUSE_MAP HG_MAP
#endif

float2 hgWarp(float2 uv)
{
#if category_warp && HG_PASS != 14 && (HG_STATIC || (HG_LOCAL_SURFACE && category_albedo != 2))
    return uv + HG_MAP(warp_map,uv).rg * float2(warp_amount_x, warp_amount_y);
#else
    return uv;
#endif
}

#if HG_LOCAL_SURFACE
float4 hgAlbedo(float2 uv, float3 normal)
{
#if category_albedo == 2
    float4 diffuse = albedo_color;
#else
    float4 base = HG_DIFFUSE_MAP(base_map,uv);
    float4 grain = HG_DIFFUSE_MAP(detail_map,uv);
#if category_albedo == 6
    float4 second = HG_DIFFUSE_MAP(detail_map2,uv);
    float4 overlay = HG_DIFFUSE_MAP(detail_map_overlay,uv);
    float4 mix = (1 - base.a) * grain + base.a * second;
    float4 diffuse = float4(base.rgb * (hgDetailGain * hgDetailGain) * mix.rgb * overlay.rgb,
                            mix.a * overlay.a);
#else
    float4 diffuse = float4(base.rgb * (grain.rgb * hgDetailGain) * albedo_color.rgb,
                            base.a * grain.a * albedo_color.a);
#endif
#endif
#if defined(pc) && !(HG_STATIC && category_self_illumination != 4 && category_self_illumination != 7)
    diffuse.rgb = lerp(diffuse.rgb, debug_tint.rgb, debug_tint.a);
    if (p_shader_pc_albedo_lighting != 0)
    {
        const float3 key = float3(0.68, 0.48, -0.6);
        const float3 fill = float3(-0.3, -0.7, -0.6);
        float weight = saturate(dot(normal,key)) * 1.2;
        weight += saturate(dot(normal,-key)) * 0.5;
        weight += saturate(dot(normal,fill)) * 0.7;
        weight += saturate(dot(normal,-fill)) * 0.4;
        diffuse.rgb *= weight;
    }
#endif
    return diffuse;
}
#endif

#if HG_PASS == 14
#ifdef pc
#define HG_VERTEX_BUFFER(pixel) albedo_texture.Load(int3(pixel, 0))
#else
#define HG_VERTEX_BUFFER(pixel) tex2D(albedo_texture, ((pixel) + hgTileOrigin.xy + 0.5) / texture_size)
#endif
#if !defined(pc) && HG_FORWARD && category_albedo == 2 && category_self_illumination == 8
// Resolve the solid base color before the vertex-color pass enters its volume loop.
float4 hgSolidVolumeColor(float2 pixel)
{
    if (actually_calc_albedo)
        return albedo_color;
    return HG_VERTEX_BUFFER(pixel);
}
#endif
#elif HG_PASS != 1
#ifdef pc
void hgSurface(float2 uv, float2 pixel, float3 vertexNormal, out float4 diffuse, out float3 normal)
{
#if HG_FORWARD
    if (actually_calc_albedo)
    {
        normal = vertexNormal;
#if HG_LOCAL_SURFACE
        diffuse = hgAlbedo(uv, normal);
#else
        diffuse = 0;
#endif
    }
    else
#endif
    {
        int3 at = int3(pixel, 0);
        normal = normal_texture.Load(at).xyz * 2 - 1;
        diffuse = albedo_texture.Load(at);
    }
}
#else
void hgReadSurface(float2 pixel, out float4 diffuse, out float3 normal)
{
    float2 at = pixel + hgTileOrigin.xy;
    float4 packed;
    asm {
        tfetch2D packed, at, normal_texture, UnnormalizedTextureCoords=true, FetchValidOnly=false, MinFilter=point, MagFilter=point, MipFilter=point, AnisoFilter=disabled
        tfetch2D diffuse, at, albedo_texture, UnnormalizedTextureCoords=true, MinFilter=point, MagFilter=point, MipFilter=point, AnisoFilter=disabled
    };
    normal = packed.xyz * 2 - 1;
}

#if HG_FORWARD
void hgLocalSurface(float2 uv, float3 vertexNormal, out float4 diffuse, out float3 normal)
{
    normal = vertexNormal;
#if HG_LOCAL_SURFACE
    diffuse = hgAlbedo(uv, normal);
#else
    diffuse = 0;
#endif
}
#endif

void hgSurface(float2 uv, float2 pixel, float3 vertexNormal, out float4 diffuse, out float3 normal)
{
#if !HG_FORWARD
    hgReadSurface(pixel, diffuse, normal);
#elif HG_LOCAL_SURFACE && (HG_PASS == 3 || (HG_PASS == 4 && (category_self_illumination != 4 || category_overlay)))
    // Match the predicated fetch blocks used by the linear-light permutations.
    if (!actually_calc_albedo)
        hgReadSurface(pixel, diffuse, normal);
    else
        hgLocalSurface(uv, vertexNormal, diffuse, normal);
#else
    if (actually_calc_albedo)
        hgLocalSurface(uv, vertexNormal, diffuse, normal);
    else
        hgReadSurface(pixel, diffuse, normal);
#endif
}
#endif
#endif
