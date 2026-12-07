#ifdef pc
SC_BUFFER(14) cbuffer SimpleLightsPS
{
    float simple_light_count;
    float3 simple_light_count_pad;
#ifdef SC_PORT_RETAIL
    float4 simple_lights[16][5];
#else
    float4 simple_lights[8][5];
#endif
};
Texture2D<float4> albedo_texture : register(t16);
#define SC_LIGHT(i, member) simple_lights[i][member]
#define SC_EMISSION_SCALE g_alt_exposure.x
#else
int simple_light_count : register(i0);
bool actually_calc_albedo : register(b0);
sampler2D sc_surface_buffer : register(s10);
// The XDK loop register addresses individual float4 rows.
#define SC_LIGHT(i, member) simple_lights[(i) + (member)]
#define SC_EMISSION_SCALE sc_other_exposure.x
#endif

struct ScVertexColorInput
{
    float4 position : SC_POSITION;
    SC_CLIP_DISTANCE
    SC_TEXCOORD_TYPE uv : TEXCOORD0;
    float3 vertexLight : TEXCOORD1;
    float3 eye : TEXCOORD2;
    float3 normal : TEXCOORD3;
    float3 bitangent : TEXCOORD4;
    float3 tangent : TEXCOORD5;
    float3 transmission : COLOR0;
    float3 fog : COLOR1;
};

float3 sc_point_light(int i, float3 position, out float3 ray)
{
    ray = SC_LIGHT(i, 0).xyz - position;
    float distanceSq = dot(ray, ray);
    ray *= rsqrt(distanceSq);
    float2 atten;
    atten.x = 1 / (SC_LIGHT(i, 0).w + distanceSq);
    atten.y = dot(ray, SC_LIGHT(i, 1).xyz);
    float4 ramp = SC_LIGHT(i, 3);
#ifdef pc
    atten = max(0.0001f, atten * ramp.xy + ramp.zw);
#else
    atten = max(0, atten * ramp.xy + ramp.zw);
#endif
    float cone = pow(atten.y, SC_LIGHT(i, 2).w) + SC_LIGHT(i, 1).w;
#ifdef pc
    return SC_LIGHT(i, 2).rgb * (saturate(atten.x) * saturate(cone));
#else
    return SC_LIGHT(i, 2).rgb * (atten.x * cone);
#endif
}

float3 sc_local_lighting(float3 position, float3 normal)
{
    float3 sum = 0;
    [loop]
    for (int i = 0; i < simple_light_count; ++i)
    {
        float3 ray = SC_LIGHT(i, 0).xyz - position;
        float distanceSq = dot(ray, ray);
        if (distanceSq >= SC_LIGHT(i, 4).x)
            continue;
        float3 direction;
        float3 radiance = sc_point_light(i, position, direction);
        sum += radiance * max(0.05f, dot(normal, direction));
    }
    return sum;
}

CrAccumOut static_per_vertex_color_ps(ScVertexColorInput pixel)
{
    float3 normal = normalize(pixel.normal);
    float coverage = sc_coverage(pixel.uv.xy);
    float4 paint;
#if SC_FORWARD
    if (actually_calc_albedo)
        paint = sc_albedo(pixel.uv.xy, normal);
    else
#endif
    {
#ifdef pc
        paint = albedo_texture.Load(int3(pixel.position.xy, 0));
#else
        float2 coord = (pixel.position.xy + sc_tile_origin + 0.5f) / texture_size;
        paint = tex2D(sc_surface_buffer, coord);
#endif
    }
    float3 glow = sc_emission(pixel.uv.xy, paint.rgb) * SC_EMISSION_SCALE;
#if SC_MULTIPLY
    float3 color = pixel.vertexLight * paint.rgb + glow;
#if category_blend_mode == 4
    color *= 2;
#endif
#else
    float3 irradiance = pixel.vertexLight + sc_local_lighting(Camera_Position_PS - pixel.eye, normal);
    float3 color = (irradiance * paint.rgb + glow) * pixel.transmission;
#if category_blend_mode != 1
    color += pixel.fog;
#endif
    color *= g_exposure.x;
#endif
    return sc_surface_targets(float4(color, sc_blend_alpha(coverage, paint.a)), true, true);
}
