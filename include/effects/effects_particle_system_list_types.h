#ifndef EFFECTS_EFFECTS_PARTICLE_SYSTEM_LIST_TYPES_H
#define EFFECTS_EFFECTS_PARTICLE_SYSTEM_LIST_TYPES_H

#include "effects/effects_particle_system_entry_types.h"

// Particle systems alive at once. PC 64-bit: MCC's effect globals budget 576 (448 at the lowest priority), the 360's
// 320 (192); converted maps carry MCC's budget and Diamondback's effect scenery alone runs 177 systems. Retail maps'
// effect globals still cap them at the 360's 320, so they behave as before.
#ifdef HALO3_64BIT
#define PARTICLE_SYSTEMS_MAXIMUM 576
#else
#define PARTICLE_SYSTEMS_MAXIMUM 320
#endif

struct s_effects_particle_system_list {
    s_effects_particle_system_entry entries[PARTICLE_SYSTEMS_MAXIMUM];
    long count;
};

#endif // EFFECTS_EFFECTS_PARTICLE_SYSTEM_LIST_TYPES_H
