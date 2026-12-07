struct Waves
{
    float3 normal_ws;
    float2 bend;
    float agitation;
    float foam;
};

#if WT_WAVE == 0
float2 slope_frame(float2 uv, float phase)
{
#ifdef pc
    uint w, h, frames;
    MT_wave_slope_array.GetDimensions(w,h,frames);
    uv += (1.5f / 1024.0f) / float2(w,h);
    float z = phase * frames - 0.5f + 1.5f / 1024.0f;
    float f0 = floor(z);
    float l0 = f0 - frames * floor(f0 / frames);
    float l1 = (f0 + 1) - frames * floor((f0 + 1) / frames);
    float2 a = WT_PLAIN(wave_slope_array, float3(uv, l0)).xy;
    float2 b = WT_PLAIN(wave_slope_array, float3(uv, l1)).xy;
    return lerp(a, b, z - f0);
#else
    float2 sample_xy;
    float3 coord = float3(uv,phase);
    asm { tfetch3D sample_xy.xy, coord, MT_wave_slope_array, MagFilter = linear,
          MinFilter = linear, MipFilter = linear, VolMagFilter = linear, VolMinFilter = linear };
    return sample_xy;
#endif
}
#else
float3 bump_direction(float2 xy)
{
    return normalize(float3(xy,sqrt(1-min(dot(xy,xy),1))));
}
#endif

Waves surface_waves(WaterFragment f)
{
    float2 ripple = 0;
    Waves wave;
    wave.foam = 0;
    [branch] if (k_is_water_interaction)
    {
#ifdef pc
        float4 field = GlobalTexture_tex_ripple_buffer_slope_height.SampleLevel(
            GlobalSampler_tex_ripple_buffer_slope_height,f.atlas.zw,0);
#else
        float4 field;
        float2 coord = f.atlas.zw;
        asm { tfetch2D field, coord, GlobalTexture_tex_ripple_buffer_slope_height,
              MagFilter = linear, MinFilter = linear };
#endif
        ripple = (field.gb - .5)*6;
        wave.foam = field.a;
    }
    wave.agitation = clamp(ripple.x + ripple.y + 1,.3,2.1);
    float2 facet, bend;
#if WT_WAVE == 0
#ifdef pc
    float2 amplitude = float2(f.t.w,f.b.w);
#else
    float2 amplitude = f.wave_info.xy;
#endif
    float4 coarse_uv = MP_wave_displacement_array_xform;
    float4 fine_uv = coarse_uv * float4(MP_detail_slope_scale_x.x,MP_detail_slope_scale_y.x,1,1);
    float2 a = slope_frame(material_uv(f.uv.xy,coarse_uv),MP_time_warp.x);
    float2 b = slope_frame(material_uv(f.uv.xy,MP_wave_slope_array_xform),MP_time_warp_aux.x);
    float2 c = slope_frame(material_uv(f.uv.xy,fine_uv),MP_time_warp.x*MP_detail_slope_scale_z.x);
    float2 range = float2(MP_slope_range_x.x,MP_slope_range_y.x);
    a = a * range - range*.5;
    b = b * range - range*.5;
    c = c * range - range*.5;
    float attenuation = 1/wave.agitation;
    float2 detail = b*(amplitude.y*attenuation) + c*(MP_detail_slope_steepness.x*attenuation);
    facet = a*(amplitude.x*attenuation) + detail;
    bend = a*max(amplitude.x*attenuation,MP_minimal_wave_disturbance.x) + detail;
#else
    float3 b = bump_direction(WT_SAMPLE(bump_map,material_uv(f.uv.xy,MP_bump_map_xform)).xy);
    float3 detail = bump_direction(WT_SAMPLE(bump_detail_map,material_uv(f.uv.xy,MP_bump_detail_map_xform)).xy);
    facet = (b.xy + detail.xy)/max(b.z,.01);
    bend = facet;
#endif
    wave.bend = bend + ripple;
    facet = facet/max(f.uv.w,1) + ripple;
    float3 up = f.n.xyz;
    float3x3 basis = float3x3(f.t.xyz,f.b.xyz,up);
    wave.normal_ws = normalize(mul(normalize(float3(facet,1)),basis));
    return wave;
}
