#ifndef INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H
#define INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H

#include "memory/data_types.h"

// PC 64-bit fix: `address` in the first union was only ever assigned 0 before setting `index = -1`
// (chud.cpp:2108), never a real pointer. Having `void *address` in the union grew it from 4 to 8 bytes
// on 64-bit, shifting `end_ticks`/`definition_value` to offset 0x10 — past the 16-byte gamestate
// allocation in chud_initialize() — so the adjacent gamestate allocation overwrote `end_ticks` with 0
// and game_sound_update_timeline() killed every Cortana/Gravemind screen effect on tick 1.
struct chud_dispose_state
{
    union { long index; long definition_index; long tag; long address; };
    long start_time;
    union { long ticks; long last_ticks; long frame; };
    union { long definition_value; long end_ticks; };
};

typedef char chud_dispose_state_size[(sizeof(chud_dispose_state) == 0x10) ? 1 : -1];

extern "C" { extern __declspec(thread) chud_dispose_state *g_chud_cinematic_state; }

static __forceinline chud_dispose_state *chud_cinematic_state() { return g_chud_cinematic_state; }

#endif // INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H
