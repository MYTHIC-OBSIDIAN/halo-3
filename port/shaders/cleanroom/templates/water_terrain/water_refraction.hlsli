struct Refraction
{
    float3 rgb;
    float3 bed;
    float transparency;
};

float2 water_screen_uv(float2 ndc)
{
    float2 unit_uv = ndc * float2(.5,-.5) + .5;
    return k_water_player_view_constant.xy + unit_uv * k_water_player_view_constant.zw;
}

#ifdef pc
float2 viewport_pixel(float2 uv)
{
    float2 first = ps_global_viewport_top_left_pixel;
    return clamp(first + uv * ps_global_viewport_res, first+.5, first+ps_global_viewport_res-.5);
}
#endif

float water_depth(float2 uv)
{
#ifdef pc
    return k_is_camera_underwater ? 0 : depth_buffer.Load(int3(viewport_pixel(uv) + 1.5f / 1024.0f,0)).r;
#else
    return tex2D(depth_buffer,uv).r;
#endif
}

float water_fog(float density, float distance_ws)
{
    return 1-saturate(1/exp(density*distance_ws));
}

float3 reconstruct_world(float2 ndc, float depth)
{
    float4 p = mul(float4(ndc,depth,1),k_water_view_xform_inverse);
    return p.xyz/p.w;
}

Refraction refract_water(WaterFragment f, float3 ndc, float2 uv, float depth, Waves waves, float3 dye)
{
    float distance_ws = length(reconstruct_world(ndc.xy,depth)-f.world.xyz);
    float2 shift = waves.bend * f.eye.yx * MP_refraction_texcoord_shift.x * saturate(3*distance_ws);
    float4 view = k_water_player_view_constant;
    float2 candidate = uv + shift * saturate(2/f.eye.w) * view.zw * waves.agitation;
    candidate = clamp(candidate,view.xy+.001,view.xy+view.zw-.001);
    float2 behind = lerp(uv,candidate,(float)(water_depth(candidate) < ndc.z));
    Refraction r;
#ifdef pc
    float2 scene_uv = clamp(ps_global_viewport_top_left_pixel * ps_global_render_pixel_size +
                            behind * ps_global_viewport_res_multipliers + (1.5f / 1024.0f) * ps_global_render_pixel_size,
                            ps_global_viewport_bounds_uv.xy,ps_global_viewport_bounds_uv.zw);
    r.bed = GlobalTexture_scene_ldr_texture.Sample(GlobalSampler_scene_ldr_texture,scene_uv).rgb;
#else
    r.bed = tex2D(GlobalTexture_scene_ldr_texture,behind).rgb;
#endif
    float2 clip_uv = float2(behind.x,1-behind.y)*2-1;
    float3 path = reconstruct_world(clip_uv,water_depth(behind))-f.world.xyz;
    float thickness = lerp(length(path),abs(path.z),MP_refraction_depth_dominant_ratio.x);
    r.transparency = saturate(1-water_fog(MP_water_murkiness.x,thickness)*waves.agitation);
    r.transparency *= saturate(1-f.eye.w/MP_refraction_extinct_distance.x);
    r.rgb = lerp(dye*waves.agitation,r.bed,r.transparency);
    return r;
}
