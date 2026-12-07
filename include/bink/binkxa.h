#ifndef BINK_BINKXA_H
#define BINK_BINKXA_H

struct XAUDIOSOURCEVOICE {
#ifdef HALO3_64BIT
    __UINTPTR_TYPE__ handle;
#else
    unsigned int handle;
#endif
};
struct SNDCHANNEL {
    XAUDIOSOURCEVOICE voice;
#ifdef HALO3_64BIT
    char private_data[92 - sizeof(void *)];
#else
    char private_data[88];
#endif
    unsigned char *buffer;
    unsigned int buffer_size;
    char parameters[8];
    int volume;
    int pan;
    int paused;
    int closing;
    unsigned int write_position;
    unsigned int locked_bytes;
    unsigned int initial_bytes;
    int : 32;
    int : 32;
    volatile unsigned int start_time;
    unsigned int reserved_time;
    int silence;
};
struct BINKSND {
    char private_data[sizeof(void *) == 8 ? 160 : 100];
    int on;
    int : 32;
    int : 32;
    int : 32;
    int : 32;
    int : 32;
    union {
        SNDCHANNEL channel;
        struct {
            char channel_prefix[108];
            int volume;
            int pan;
            char playback_state[40];
        };
    };
    unsigned int mix_bins_enabled;
    unsigned int reserved;
    unsigned int mix_bin_count;
    unsigned int reserved_mix;
    unsigned int mix_bins[12];
};
struct XMAPACKETPOSITION {
    unsigned long ReadOffset;
    unsigned short SampleIndex;
};
union XAUDIOPACKETPOSITION {
    unsigned long Position;
    XMAPACKETPOSITION XMAPosition[6];
};
extern "C" {
// match: 0x1380e0: SDK header adoption is blocked by this unit's current types/API arguments: 'XAUDIOPACKETPOSITION' : 'union' type redefinition.
long XAudioSourceVoice_Stop(XAUDIOSOURCEVOICE voice, unsigned char immediate);
// match: 0x137bd8: SDK header adoption is blocked by this unit's current types/API arguments: 'XAUDIOPACKETPOSITION' : 'union' type redefinition.
#ifdef HALO3_64BIT
int XAudioVoice_GetVoiceState(__UINTPTR_TYPE__ voice, unsigned char *state);
#else
int XAudioVoice_GetVoiceState(int voice, unsigned char *state);
#endif
// match: 0x6c02d0: SDK header adoption is blocked by this unit's current types/API arguments: 'XAUDIOPACKETPOSITION' : 'union' type redefinition.
#ifdef HALO3_64BIT
int XAudioSourceVoice_SetPacketPosition(__UINTPTR_TYPE__ voice, const XAUDIOPACKETPOSITION *position);
#else
int XAudioSourceVoice_SetPacketPosition(int voice, const XAUDIOPACKETPOSITION *position);
#endif
// match: 0x13ec40: SDK header adoption is blocked by this unit's current types/API arguments: 'XAUDIOPACKETPOSITION' : 'union' type redefinition.
#ifdef HALO3_64BIT
int XAudioSourceVoice_Start(__UINTPTR_TYPE__ voice, unsigned char flags);
#else
int XAudioSourceVoice_Start(int voice, unsigned char flags);
#endif
}

void start_streaming(SNDCHANNEL *channel);
int Unlock(BINKSND *sound, unsigned int byte_count);

struct BINK;
void set_rate_volume_and_pan(BINKSND *sound);
int Open(BINKSND *sound, unsigned int frequency, int bits, int channels,
         unsigned int flags, BINK *bink);
typedef int (*BINKSNDOPEN)(BINKSND *, unsigned int, int, int, unsigned int, BINK *);


extern "C" {
#ifdef HALO3_64BIT
unsigned long XAudioVoice_Release(__UINTPTR_TYPE__ voice);
#else
unsigned long XAudioVoice_Release(int voice);
#endif
extern int g_bink_xaudio_voice_count;
}

#endif
