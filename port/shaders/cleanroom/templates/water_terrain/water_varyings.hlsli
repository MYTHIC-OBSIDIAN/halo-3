struct WaterFragment
{
#ifdef VERTEX_SHADER
    float4 screen : WT_CLIP_POSITION;
#elif defined(pc)
    float4 screen : SV_Position;
#endif
    float4 uv : TEXCOORD0;
    float4 n : TEXCOORD1;
    float4 t : TEXCOORD2;
    float4 b : TEXCOORD3;
    float4 clip_pos : TEXCOORD4;
    float4 eye : TEXCOORD5;
    float4 world : TEXCOORD6;
#ifndef pc
    float4 wave_info : TEXCOORD7;
#endif
    float4 shore : TEXCOORD8;
    float4 atlas : TEXCOORD9;
    float4 extinction : TEXCOORD10;
    float4 scatter : TEXCOORD11;
};
