// The loading screen uploads four matrix rows, one per Xbox float register.
float4 loading_project(float3 position, float4 rows[4])
{
    float4 p = float4(position, 1);
    return float4(dot(p, rows[0]), dot(p, rows[1]), dot(p, rows[2]), dot(p, rows[3]));
}

float3 loading_cylinder(float angle, float radius, float height)
{
    return float3(cos(angle) * radius, height, sin(angle) * radius);
}
