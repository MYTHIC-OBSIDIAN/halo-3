#ifndef CR_VERTEX_GLOBALS
#define CR_VERTEX_GLOBALS
// DXIL assigns implicit b-slots to live buffers in declaration order.
// Vulkan uses the corresponding template-wide binding numbers.
CR_BUFFER(1) cbuffer ViewVS
{
    float4x4 View_Projection, View;
    float4x2 Screen;
    float4 v_clip_plane;
    float vs_total_time;
    float3 vs_total_time_pad;
    bool v_always_true;
};
CR_BUFFER(3) cbuffer AtmosphereVS
{
    float4 v_atmosphere_constant_0;
    float4 v_atmosphere_constant_1;
    float4 v_atmosphere_constant_2;
    float4 v_atmosphere_constant_3;
    float4 v_atmosphere_constant_4;
    float4 v_atmosphere_constant_5;
    float4 v_atmosphere_constant_extra;
};
CR_BUFFER(4) cbuffer LightingVS
{
    float4 v_lighting_constant_0;
    float4 v_lighting_constant_1;
    float4 v_lighting_constant_2;
    float4 v_lighting_constant_3;
    float4 v_lighting_constant_4;
    float4 v_lighting_constant_5;
    float4 v_lighting_constant_6;
    float4 v_lighting_constant_7;
    float4 v_lighting_constant_8;
    float4 v_lighting_constant_9;
};
CR_BUFFER(5) cbuffer DynamicLightClipVS { float4 v_dynamic_light_clip_plane[6]; };
CR_BUFFER(6) cbuffer ShadowProjVS { float4x4 Shadow_Projection; };
CR_BUFFER(15) cbuffer VertexCompressionVS
{
    float4 Position_Compression_Scale, Position_Compression_Offset, UV_Compression_Scale_Offset;
};

cbuffer SkinningVS : register(b12) { float4 Nodes[70][3]; };
#endif
