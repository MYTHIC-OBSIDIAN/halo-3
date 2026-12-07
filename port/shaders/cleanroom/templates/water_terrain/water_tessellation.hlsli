#ifdef VERTEX_SHADER
#ifdef pc
// The PC renderer provides pre-tessellated geometry for the surface passes.
float4 water_tessellation_vs(uint vertex_id : SV_VertexID) : SV_Position
{
    return 0;
}
#else
float4 export_base : register(c130);
float triangle_offset : register(c131);
float3 tess_eye : register(c132);
float3 tess_forward : register(c133);
float tess_diagonal_sine : register(c134);
float4 export_guard : register(c135);
bool screenshot : register(b104);

float divisions(float3 a, float3 b)
{
    float3 mid = (a+b)*.5;
    float half_span = length(a-mid);
    float distance_ws = max(.001,length(mid-tess_eye));
    if (distance_ws < 5/tess_diagonal_sine || half_span > distance_ws)
        return 15;
    float fade = saturate(1-distance_ws/40);
    return min(15, (half_span/distance_ws)*(100*(fade*fade))/tess_diagonal_sine);
}

bool within_view(float3 a, float3 b, float3 c)
{
    float3 mid = (a+b+c)*.33333;
    float radius = max(length(a-mid),max(length(b-mid),length(c-mid)));
    float3 ray = mid-tess_eye;
    float dist = length(ray);
    if (radius > dist) return true;

    // Subtract the sphere's angular radius from the angle to its center.
    float s = radius/dist;
    float cs = sqrt(1-s*s);
    float axis = dot(normalize(ray),tess_forward);
    float side = sqrt(1-axis*axis);
    float near_sine = side*cs - axis*s;
    if (near_sine < 0) return true;
    if (axis*cs + side*s < 0) return false;
    return !(near_sine > tess_diagonal_sine);
}

void emit_factor(float index, float value)
{
    const float4 stride = float4(0,1,0,0);
    asm {
        alloc export=1
        mad eA, index, stride, export_base
        mov eM0, value
    };
}

void water_tessellation_vs(uint vertex_id : INDEX)
{
    int face_index = vertex_id + triangle_offset;
    float3 factors = 15;
    if (!screenshot)
    {
        float4 ia, ib, ic;
        float4 corner0, corner1, corner2;
        asm {
            vfetch ia, face_index, color0
            vfetch ib, face_index, color1
            vfetch ic, face_index, color2
            vfetch corner0, ia.x, position0
            vfetch corner1, ib.x, position0
            vfetch corner2, ic.x, position0
        };
        factors = float3(divisions(corner0.xyz,corner1.xyz),divisions(corner1.xyz,corner2.xyz),divisions(corner2.xyz,corner0.xyz)) * within_view(corner0.xyz,corner1.xyz,corner2.xyz);
    }
    int first = 3*face_index;
    emit_factor(first,factors.x);
    emit_factor(first+1,factors.y);
    emit_factor(first+2,factors.z);
    // Drain the export pipeline before ending the invocation.
    asm {
        alloc export=1
        mad eA, export_guard.y, export_guard.yyyy, export_guard.yyyy
        alloc export=1
        mad eA, export_guard.z, export_guard.zzzz, export_guard.zzzz
    };
}
#endif
#else
#ifdef pc
float4 water_tessellation_ps(float4 pixel : SV_Position) : WT_RT0
#else
float4 water_tessellation_ps(float2 pixel : VPOS) : WT_RT0
#endif
{
    return float4(0,1,2,3);
}
#endif
