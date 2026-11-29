#ifndef INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H
#define INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H

#include "memory/data_types.h"

// The cortana effect's state is 16 bytes of game state (chud_initialize reserves 16), on the PC as on the console: its
// first word is never a pointer of the PC's size (with one, the state took 24 bytes there and its last word, the
// effect's end, lay past its reservation, so the next state member zeroed it and every effect stopped one tick in).
#if defined(_XBOX) && !defined(__clang__)
#define CHUD_DISPOSE_STATE_ADDRESS void *address
#else
#define CHUD_DISPOSE_STATE_ADDRESS long address
#endif
struct chud_dispose_state
{
    union { long index; long definition_index; long tag; CHUD_DISPOSE_STATE_ADDRESS; };
    long start_time;
    union { long ticks; long last_ticks; long frame; };
    union { long definition_value; long end_ticks; };
};

typedef char chud_dispose_state_size[(sizeof(chud_dispose_state) == 0x10) ? 1 : -1];

extern "C" { extern __declspec(thread) chud_dispose_state *g_chud_cinematic_state; }

static __forceinline chud_dispose_state *chud_cinematic_state() { return g_chud_cinematic_state; }

#endif // INTERFACE_CHUD_CHUD_DISPOSE_STATE_TYPES_H
