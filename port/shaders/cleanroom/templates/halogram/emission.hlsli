#if category_self_illumination == 9
#ifndef pc
float2 hgScopeTap(float2 uv, float2 corner)
{
    float4 tap;
    float dx = corner.x, dy = corner.y;
    asm { tfetch2D tap, uv, self_illum_map, OffsetX=dx, OffsetY=dy };
    return tap.rg;
}
#endif
#endif

#if category_self_illumination == 8
void hgIntegrateLayer(inout float2 uv, inout float weight, inout float3 sum, float2 stepUV)
{
    sum += weight * HG_SAMPLE(self_illum_map,uv).rgb;
    uv -= stepUV;
    weight *= depth_darken;
}
#endif

float3 hgEmission(float2 uv, inout float3 diffuse, float3 tangentEye)
{
#if category_self_illumination == 1
    float3 glow = HG_MAP(self_illum_map,uv).rgb * self_illum_color.rgb;
#elif category_self_illumination == 2
    float3 weights = HG_MAP(self_illum_map,uv).rgb;
    float3 glow = (weights.r * channel_a.a) * channel_a.rgb
                + (weights.g * channel_b.a) * channel_b.rgb
                + (weights.b * channel_c.a) * channel_c.rgb;
#elif category_self_illumination == 3
    float mask = HG_MAP(alpha_mask_map,uv).a;
    float noiseA = HG_MAP(noise_map_a,uv).r;
    float noiseB = HG_MAP(noise_map_b,uv).r;
    float field = 1 - abs(noiseA - noiseB);
    float middle = field > 0 ? pow(field, thinness_medium) : (thinness_medium <= 0 ? 1 : 0);
    float core = field > 0 ? pow(field, thinness_sharp) : (thinness_sharp <= 0 ? 1 : 0);
    float rim = field > 0 ? pow(field, thinness_wide) : (thinness_wide <= 0 ? 1 : 0);
    float outerBand = rim - middle;
    float innerBand = middle - core;
    float3 glow = (color_medium.rgb * color_medium.a * innerBand
                 + color_sharp.rgb * color_sharp.a * core
                 + color_wide.rgb * color_wide.a * outerBand) * mask;
#elif category_self_illumination == 4
    float3 glow = diffuse * self_illum_color.rgb;
    diffuse = 0;
#elif category_self_illumination == 5
    float3 light = HG_MAP(self_illum_map,uv).rgb;
    float3 grain = HG_MAP(self_illum_detail_map,uv).rgb;
    float3 glow = light * (grain * hgDetailGain) * self_illum_color.rgb;
#elif category_self_illumination == 7
    float3 light = HG_MAP(self_illum_map,uv).rgb;
    float ramp = light.g * 10.0f - 9.0f;
#ifdef pc
    float lift = max(ramp, 0.0f);
#else
    float lift = max(0.0f, ramp);
#endif
    float3 baseLight = lift + (1 - lift) * diffuse;
    float3 tint = primary_change_color_blend * primary_change_color
                + (1 - primary_change_color_blend) * self_illum_color.rgb;
    return baseLight * tint * self_illum_intensity * light;
#elif category_self_illumination == 8
    float2 cursor;
    float3 integral = 0;
    float transmission = 1;
    cursor = hgCoordinates(uv, self_illum_map_xform);
#if HG_PASS == 14
    float2 travel = tangentEye.xy;
#else
    float2 travel = tangentEye.xy * self_illum_map_xform.xy
                  * float2(texcoord_aspect_ratio, 1) * layer_depth;
#endif
#ifdef pc
    float2 stride = travel / (layers_of_4 * 4);
#else
    float inverseSamples = 1.0 / (layers_of_4 * 4);
    float2 stride = travel * inverseSamples;
#endif
    for (int group = 0; group < layers_of_4; ++group)
    {
        hgIntegrateLayer(cursor, transmission, integral, stride);
        hgIntegrateLayer(cursor, transmission, integral, stride);
        hgIntegrateLayer(cursor, transmission, integral, stride);
        hgIntegrateLayer(cursor, transmission, integral, stride);
    }
#ifdef pc
    float3 mean = layers_of_4 > 0 ? integral / (layers_of_4 * 4) : (float3)0;
#else
    float3 mean = integral * inverseSamples;
#endif
    float3 glow = pow(max(mean, 1e-30f), layer_contrast) * self_illum_color.rgb;
#elif category_self_illumination == 9
    float2 center = hgCoordinates(uv, self_illum_map_xform);
#ifdef pc
    uint2 size;
    self_illum_map.image.GetDimensions(size.x, size.y);
    float2 halfStep = 0.5 / float2(size);
    float2 a = HG_SAMPLE(self_illum_map,center + halfStep).rg;
    float2 b = HG_SAMPLE(self_illum_map,float2(center.x-halfStep.x,center.y+halfStep.y)).rg;
    float2 c = HG_SAMPLE(self_illum_map,center - halfStep).rg;
    float2 d = HG_SAMPLE(self_illum_map,float2(center.x+halfStep.x,center.y-halfStep.y)).rg;
    float2 heat = (a + b + c + d) * 0.25;
#else
    float2 heat = (hgScopeTap(center, float2( 0.5, 0.5))
                 + hgScopeTap(center, float2(-0.5, 0.5))
                 + hgScopeTap(center, float2(-0.5,-0.5))
                 + hgScopeTap(center, float2( 0.5,-0.5))) * 0.25;
#endif
    float3 glow = heat.r * self_illum_color.rgb + (1 - heat.r) * heat.g * self_illum_heat_color;
#endif
#if category_self_illumination != 7
    return glow * self_illum_intensity;
#endif
}
