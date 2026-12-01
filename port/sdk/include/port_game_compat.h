// Forced-included on every halo3_game TU (both Linux and Windows) via port/build/CMakeLists.txt.
// Neutralizes Xbox 360 MSVC decompilation hints that become UB/crashes under Clang PC codegen.
#ifndef PORT_GAME_COMPAT_H
#define PORT_GAME_COMPAT_H

// Neutralize Xbox 360 MSVC __assume(0) hints on switch defaults. Without this, Clang treats
// __assume(0) as __builtin_unreachable(), deletes switch bounds checks, and indexes jump_table[-1]
// on unexpected runtime enum values (e.g. motor_system_biped.cpp _mode_none during Scarab combat).
#ifdef __clang__
#define __assume(x) ((void)0)
#endif

#endif
