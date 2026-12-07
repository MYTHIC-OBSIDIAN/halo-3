#ifdef pc
FX_VK(FX_COMPRESSION_SLOT) cbuffer VertexCompressionVS
{
    float4 meshScale;
    float4 meshBias;
    float4 uvTransform;
};
#else
float4 meshScale : register(c12);
float4 meshBias : register(c13);
float4 uvTransform : register(c14);
#endif
