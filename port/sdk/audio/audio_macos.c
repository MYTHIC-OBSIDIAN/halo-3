// HALOutput pulls stereo float frames. The mixer is the sole producer and
// the real-time callback is the sole consumer of this bounded ring.
#include "audio_host.h"
#include <AudioUnit/AudioUnit.h>
#include <CoreAudio/CoreAudio.h>
#include <stdatomic.h>
#include <stdint.h>
#include <string.h>

enum { channels = 2, capacity = 8192 };
static AudioUnit unit;
static float ring[capacity][channels];
static _Atomic unsigned produced, consumed;

static OSStatus render(void *ctx, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *time,
                       UInt32 bus, UInt32 frames, AudioBufferList *io)
{
    (void)ctx; (void)flags; (void)time; (void)bus;
    if (io->mNumberBuffers != 1 || io->mBuffers[0].mDataByteSize < frames * sizeof(ring[0]))
        return kAudio_ParamError;
    float *out = io->mBuffers[0].mData;
    unsigned head = atomic_load_explicit(&consumed, memory_order_relaxed);
    unsigned count = atomic_load_explicit(&produced, memory_order_acquire) - head;
    if (count > frames) count = frames;
    unsigned pos = head % capacity;
    unsigned first = count < capacity - pos ? count : capacity - pos;
    memcpy(out, ring[pos], first * sizeof(ring[0]));
    memcpy(out + first * channels, ring, (count - first) * sizeof(ring[0]));
    memset(out + count * channels, 0, (frames - count) * sizeof(ring[0]));
    atomic_store_explicit(&consumed, head + count, memory_order_release);
    return noErr;
}

static int write_frames(const float *in, unsigned frames)
{
    unsigned stalls = 0;
    while (frames) {
        unsigned tail = atomic_load_explicit(&produced, memory_order_relaxed);
        unsigned free_frames = capacity - (tail - atomic_load_explicit(&consumed, memory_order_acquire));
        if (!free_frames) {
            if (++stalls >= 2000) return 0;
            port_audio_host_sleep_us(1000);
            continue;
        }
        stalls = 0;
        unsigned pos = tail % capacity;
        unsigned count = free_frames < frames ? free_frames : frames;
        if (count > capacity - pos) count = capacity - pos;
        memcpy(ring[pos], in, count * sizeof(ring[0]));
        atomic_store_explicit(&produced, tail + count, memory_order_release);
        frames -= count;
        in += count * channels;
    }
    return 1;
}

static void close_device(void)
{
    if (!unit) return;
    AudioOutputUnitStop(unit);
    AudioUnitUninitialize(unit);
    AudioComponentInstanceDispose(unit);
    unit = NULL;
}

int port_audio_host_open(const char *forced, unsigned requested_channels, port_audio_sink *sink)
{
    if (requested_channels != channels || (forced && *forced && strcmp(forced, "coreaudio")))
        return 0;
    AudioComponentDescription desc = { kAudioUnitType_Output, kAudioUnitSubType_HALOutput,
                                      kAudioUnitManufacturer_Apple, 0, 0 };
    AudioComponent component = AudioComponentFindNext(NULL, &desc);
    if (!component || AudioComponentInstanceNew(component, &unit) != noErr) return 0;
    AudioObjectPropertyAddress address = { kAudioHardwarePropertyDefaultOutputDevice,
        kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
    AudioDeviceID device;
    UInt32 size = sizeof(device);
    AudioStreamBasicDescription format = {48000, kAudioFormatLinearPCM,
        kAudioFormatFlagsNativeFloatPacked, sizeof(ring[0]), 1, sizeof(ring[0]), channels, 32, 0};
    AURenderCallbackStruct callback = {render, NULL};
    atomic_store(&produced, 0);
    atomic_store(&consumed, 0);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &address, 0, NULL, &size, &device) ||
        AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &device, size) ||
        AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &format, sizeof(format)) ||
        AudioUnitSetProperty(unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &callback, sizeof(callback)) ||
        AudioUnitInitialize(unit) || AudioOutputUnitStart(unit)) {
        close_device();
        return 0;
    }
    *sink = (port_audio_sink){"coreaudio", channels, port_audio_padded, write_frames, close_device};
    return 1;
}
