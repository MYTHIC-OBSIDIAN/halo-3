// One control point carries all three water corners and the unrounded edge levels.
struct WaterPatchFactors
{
    float outer[3] : SV_TessFactor;
    float inner : SV_InsideTessFactor;
};

#ifdef DOMAIN_SHADER
[domain("tri")]
WaterFragment water_patch_ds(WaterPatchFactors factors, const OutputPatch<WaterMesh, 1> patch,
                             float3 weights : SV_DomainLocation)
{
    WaterMesh mesh = patch[0];
    mesh.bary = weights.zyx;
    return WT_JOIN(entry_point,_vs)(mesh);
}
#else
WaterMesh water_patch_vs(WaterMesh mesh)
{
    return mesh;
}

WaterPatchFactors water_patch_factors(const InputPatch<WaterMesh, 1> patch)
{
    float3 edge = patch[0].bary;
    WaterPatchFactors factors;
    factors.outer[0] = edge.y;
    factors.outer[1] = edge.z;
    factors.outer[2] = edge.x;
    factors.inner = min(edge.x, min(edge.y, edge.z));
    return factors;
}

[domain("tri")]
[partitioning("fractional_even")]
[outputtopology("triangle_cw")]
[outputcontrolpoints(1)]
[patchconstantfunc("water_patch_factors")]
WaterMesh water_patch_hs(const InputPatch<WaterMesh, 1> patch, uint id : SV_OutputControlPointID)
{
    return patch[id];
}
#endif
