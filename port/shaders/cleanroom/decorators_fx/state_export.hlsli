// Xenos interprets the constant portion of eA as a stream descriptor and
// the y lane as the element address. Each allocation commits one format.
struct ExportStream { float4 descriptor; float2 strideBase; };
ExportStream fxStreams[FX_PLANES] : register(FX_STREAM_REGISTER);
float4 drainDescriptor : register(FX_DRAIN_REGISTER);

void export_fields(int id, float4 payload[FX_PLANES])
{
    const float4 addressMask = float4(0,1,0,0);
    for (int i = 0; i < FX_PLANES; ++i)
    {
        int element = id * fxStreams[i].strideBase.x + fxStreams[i].strideBase.y;
        float4 streamBase = fxStreams[i].descriptor;
        float4 data = payload[i];
        asm {
            alloc export=1
            mad eA, element, addressMask, streamBase
            mov eM0, data
        };
    }
    asm {
        alloc export=1
        mad eA, drainDescriptor.y, drainDescriptor.yyyy, drainDescriptor.yyyy
    };
    asm {
        alloc export=1
        mad eA, drainDescriptor.z, drainDescriptor.zzzz, drainDescriptor.zzzz
    };
}
