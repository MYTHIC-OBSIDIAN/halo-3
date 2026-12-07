#ifndef CR_PARTICLE_CUSTOM_SLOTS
#define CR_PARTICLE_CUSTOM_SLOTS
#ifdef pc
#ifdef __spirv__
#define CR_GLOBAL_SLOT(slot) : register(slot)
#else
#define CR_GLOBAL_SLOT(slot)
#endif
#define CR_MAP2D(name, slot) Texture2D<float4> MT_##name : register(t##slot); SamplerState MS_##name : register(s##slot)
#define CR_SAMPLE(name, uv) MT_##name.Sample(MS_##name, uv)
#define CR_SAMPLE_BIASED(name, uv) MT_##name.SampleBias(MS_##name, uv, mipBias)
#define CR_TARGET0 SV_Target0
#define CR_TARGET1 SV_Target1
#define CR_TARGET2 SV_Target2
#define CR_POSITION SV_Position
#else
#define CR_MAP2D(name, slot) sampler2D name : register(s##slot)
#define CR_SAMPLE(name, uv) tex2D(name, uv)
#define CR_SAMPLE_BIASED(name, uv) tex2D(name, uv)
#define CR_TARGET0 COLOR0
#define CR_TARGET1 COLOR1
#define CR_TARGET2 COLOR2
#define CR_POSITION VPOS
#endif
#endif
