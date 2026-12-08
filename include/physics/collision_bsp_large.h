#ifndef PHYSICS_COLLISION_BSP_LARGE_H
#define PHYSICS_COLLISION_BSP_LARGE_H

// Port extension: large structure collision BSPs (maps converted from MCC/Halo Online whose collision has more than
// 32767 planes or 2D nodes). Not part of the retail game; compiled only into the PC build. A retail BSP never carries
// the signature below, so every retail map takes the original code paths unchanged.
//
// A large BSP keeps the retail element layouts for everything except two blocks:
//   bsp3d_nodes       retail 64-bit nodes, but the plane is read as an unsigned 16-bit index (up to 65535 planes)
//   planes            retail; the converter orders the planes so every surface plane is below 32768, which keeps
//                     surface plane designators (index | 0x8000 flip) and everything that reads them retail
//   leaves            retail
//   bsp2d_references  collision_large_reference (8 bytes): plane designator index | 0x80000000 flip,
//                     2D node index or 0x80000000 | surface index (-1 none)
//   bsp2d_nodes       collision_large_bsp2d_node (20 bytes): children as above
//   surfaces, edges, vertices: retail
// The signature is the definition word of the bsp3d_nodes block header (unused by the game at run time).
// A BSP with more than 65536 planes (Digsite's Beachhead: 73378) has the signature 'lbs2' and wide 3D nodes: front
// child in bits 63..41, back child in 40..18, plane in 17..0 (unsigned, up to 262143 planes); a child is a node index,
// 0x400000 | leaf index, or 0x7fffff for none. Read here as the 24-bit children of the other layout.

#include "physics/collision_bsp_types.h"
#include "physics/bsp3d.h"
#include "math/real_math_types.h"

#if !defined(_XBOX) || defined(__clang__)
#define COLLISION_BSP_LARGE_SUPPORT 1
#else
#define COLLISION_BSP_LARGE_SUPPORT 0
#endif

enum
{
    k_collision_bsp_large_signature = 0x6c627370, // 'lbsp'
    k_collision_bsp_large_wide_signature = 0x6c627332, // 'lbs2'
};

struct collision_large_reference
{
    long plane_index;
    long node_index;
};

struct collision_large_bsp2d_node
{
    real_plane2d plane;
    long children[2];
};

#if !defined(_WIN64) && !defined(__LP64__)
typedef char collision_large_reference_size[(sizeof(collision_large_reference) == 8) ? 1 : -1];
typedef char collision_large_bsp2d_node_size[(sizeof(collision_large_bsp2d_node) == 20) ? 1 : -1];
#endif

#if COLLISION_BSP_LARGE_SUPPORT
// the raw 32-bit definition word of a tag block header
static __forceinline unsigned int collision_bsp_large_block_definition_word(const void *block_definition)
{
    return *(const unsigned int *)block_definition;
}

static __forceinline bool collision_bsp_large_signature_test(unsigned int word)
{
    return word == k_collision_bsp_large_signature || word == k_collision_bsp_large_wide_signature;
}

static __forceinline bool collision_bsp_is_large(const collision_bsp *bsp)
{
    return collision_bsp_large_signature_test(collision_bsp_large_block_definition_word(&bsp->bsp3d_nodes.definition));
}

static __forceinline bool collision_bsp_large_is_wide(const collision_bsp *bsp)
{
    return collision_bsp_large_block_definition_word(&bsp->bsp3d_nodes.definition) == k_collision_bsp_large_wide_signature;
}

// a large BSP's 3D node child (0: back, 1: front) as the 24-bit layout has it: a node index, a leaf with bit 23 set,
// or -1 for none
static __forceinline long collision_bsp_large_node_child(const bsp3d_node *node, bool wide, long child)
{
    if (!wide)
        return (long)(child ? node->front_child : node->back_child);
    const unsigned long long raw = *(const unsigned long long *)node;
    const unsigned long value = (unsigned long)((raw >> (child ? 41 : 18)) & 0x7fffff);
    if (value == 0x7fffff)
        return -1;
    if (value & 0x400000)
        return (long)(0xff800000UL | (value & 0x3fffff));
    return (long)value;
}

static __forceinline long collision_bsp_large_node_plane(const bsp3d_node *node, bool wide)
{
    if (!wide)
        return (long)(unsigned short)node->plane;
    return (long)(*(const unsigned long long *)node & 0x3ffff);
}
#endif

#endif // PHYSICS_COLLISION_BSP_LARGE_H
