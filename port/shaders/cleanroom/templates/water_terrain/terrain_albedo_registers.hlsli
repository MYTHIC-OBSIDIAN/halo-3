// Register pairs are (PC material row or texture index, Xenos register).
#define WT_ALBEDO_COMMON_1(r0, r1, r2, r3) \
    WT_P(debug_tint, r0) \
    WT_P(blend_map_xform, r1) \
    WT_P(global_albedo_tint, r2) \
    WT_T2(blend_map, r3)
#define WT_ALBEDO_COMMON_2(r0, r1, r2, r3, r4, r5, r6) \
    WT_P(debug_tint, r0) \
    WT_P(blend_map_xform, r1) \
    WT_P(global_albedo_tint, r2) \
    WT_P(dynamic_material, r3) \
    WT_P(transition_sharpness, r4) \
    WT_P(transition_threshold, r5) \
    WT_T2(blend_map, r6)
#define WT_ALBEDO_LAYER_3(i, r0, r1, r2, r3, r4, r5, r6, r7) \
    WT_P(base_map_m_##i##_xform, r0) \
    WT_P(detail_map_m_##i##_xform, r1) \
    WT_P(bump_map_m_##i##_xform, r2) \
    WT_P(detail_bump_m_##i##_xform, r3) \
    WT_T2(base_map_m_##i, r4) \
    WT_T2(detail_map_m_##i, r5) \
    WT_T2(bump_map_m_##i, r6) \
    WT_T2(detail_bump_m_##i, r7)
#define WT_ALBEDO_LAYER_4(i, r0, r1, r2, r3, r4, r5) \
    WT_P(base_map_m_##i##_xform, r0) \
    WT_P(detail_map_m_##i##_xform, r1) \
    WT_P(bump_map_m_##i##_xform, r2) \
    WT_T2(base_map_m_##i, r3) \
    WT_T2(detail_map_m_##i, r4) \
    WT_T2(bump_map_m_##i, r5)

#if WT_VARIANT == 1000000 || \
    WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000010 || \
    WT_VARIANT == 1000020 || \
    WT_VARIANT == 1000100 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1000120 || \
    WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1001120 || \
    WT_VARIANT == 1001201 || \
    WT_VARIANT == 1002002 || \
    WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1011210 || \
    WT_VARIANT == 1020002 || \
    WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021002 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
#endif
#if WT_VARIANT == 1011220 || \
    WT_VARIANT == 1022120
WT_ALBEDO_COMMON_1((c0, c0), (c1, c0), (c2, c98), (0, 0))
#endif
#if WT_MORPH == 1
WT_ALBEDO_COMMON_2((c0, c0), (c1, c98), (c2, c99), (c3, c234), (c4, c235), (c5, c100), (0, 0))
#endif
#if WT_VARIANT == 1000000 || \
    WT_VARIANT == 1000010 || \
    WT_VARIANT == 1000020 || \
    WT_VARIANT == 1000100 || \
    WT_VARIANT == 1000120 || \
    WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001120 || \
    WT_VARIANT == 1001201
WT_ALBEDO_LAYER_3(0, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 1), (2, 2), (3, 3), (4, 4))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 1), (2, 2), (3, 3))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011210
WT_ALBEDO_LAYER_3(0, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 2), (2, 3), (3, 4), (4, 5))
#endif
#if WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 2), (2, 3), (3, 4))
#endif
#if WT_VARIANT == 1011220
WT_ALBEDO_LAYER_3(0, (c3, c99), (c4, c234), (c5, c235), (c6, c100), (1, 0), (2, 2), (3, 3), (4, 4))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1021002
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 3), (2, 4), (3, 5))
#endif
#if WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_ALBEDO_LAYER_3(0, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 3), (2, 4), (3, 5), (4, 6))
#endif
#if WT_VARIANT == 1110010
WT_ALBEDO_LAYER_3(0, (c6, c101), (c7, c102), (c8, c103), (c9, c104), (1, 2), (2, 3), (3, 4), (4, 5))
#endif
#if WT_VARIANT == 1101012
WT_ALBEDO_LAYER_4(0, (c6, c101), (c7, c102), (c8, c103), (1, 1), (2, 2), (3, 3))
#endif
#if WT_VARIANT == 1000000 || \
    WT_VARIANT == 1000010 || \
    WT_VARIANT == 1000020 || \
    WT_VARIANT == 1000100 || \
    WT_VARIANT == 1000120 || \
    WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001120
WT_ALBEDO_LAYER_3(1, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 5), (6, 6), (7, 7), (8, 8))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 4), (5, 5), (6, 6))
#endif
#if WT_VARIANT == 1002002
WT_ALBEDO_LAYER_3(1, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 1), (2, 2), (3, 3), (4, 4))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110
WT_ALBEDO_LAYER_3(1, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 6), (6, 7), (7, 8), (8, 9))
#endif
#if WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 5), (5, 6), (6, 7))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1021002
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 6), (5, 7), (6, 8))
#endif
#if WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_ALBEDO_LAYER_3(1, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 7), (6, 8), (7, 9), (8, 14))
#endif
#if WT_VARIANT == 1022120
WT_ALBEDO_LAYER_3(1, (c3, c99), (c4, c234), (c5, c235), (c6, c100), (1, 0), (2, 3), (3, 4), (4, 5))
#endif
#if WT_VARIANT == 1110010
WT_ALBEDO_LAYER_3(1, (c10, c105), (c11, c106), (c12, c107), (c13, c236), (5, 6), (6, 7), (7, 8), (8, 9))
#endif
#if WT_VARIANT == 1101012
WT_ALBEDO_LAYER_4(1, (c9, c104), (c10, c105), (c11, c106), (4, 4), (5, 5), (6, 6))
#endif
#if WT_VARIANT == 1122122
WT_ALBEDO_LAYER_3(1, (c6, c101), (c7, c102), (c8, c103), (c9, c104), (1, 3), (2, 4), (3, 5), (4, 6))
#endif
#if WT_VARIANT == 1000000 || \
    WT_VARIANT == 1000010 || \
    WT_VARIANT == 1000100 || \
    WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110
WT_ALBEDO_LAYER_3(2, (c11, c106), (c12, c107), (c13, c236), (c14, c237), (9, 9), (10, 14), (11, 15), (12, 16))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 7), (8, 8), (9, 9))
#endif
#if WT_VARIANT == 1001201 || \
    WT_VARIANT == 1002002
WT_ALBEDO_LAYER_3(2, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 5), (6, 6), (7, 7), (8, 8))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011110
WT_ALBEDO_LAYER_3(2, (c11, c106), (c12, c107), (c13, c236), (c14, c237), (9, 14), (10, 15), (11, 16), (12, 17))
#endif
#if WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 8), (8, 9), (9, 14))
#endif
#if WT_VARIANT == 1011210
WT_ALBEDO_LAYER_3(2, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 6), (6, 7), (7, 8), (8, 9))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1021002
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 9), (8, 14), (9, 15))
#endif
#if WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110
WT_ALBEDO_LAYER_3(2, (c11, c106), (c12, c107), (c13, c236), (c14, c237), (9, 15), (10, 16), (11, 17), (12, 18))
#endif
#if WT_VARIANT == 1110010
WT_ALBEDO_LAYER_3(2, (c14, c237), (c15, c238), (c16, c239), (c17, c240), (9, 14), (10, 15), (11, 16), (12, 17))
#endif
#if WT_VARIANT == 1101012
WT_ALBEDO_LAYER_4(2, (c12, c107), (c13, c236), (c14, c237), (7, 7), (8, 8), (9, 9))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 14), (11, 15), (12, 16))
#endif
#if WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001201 || \
    WT_VARIANT == 1002002
WT_ALBEDO_LAYER_3(3, (c11, c106), (c12, c107), (c13, c236), (c14, c237), (9, 9), (10, 14), (11, 15), (12, 16))
#endif
#if WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 15), (11, 16), (12, 17))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1021002
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 16), (11, 17), (12, 18))
#endif
#if WT_VARIANT == 1101012
WT_ALBEDO_LAYER_4(3, (c15, c238), (c16, c239), (c17, c240), (10, 14), (11, 15), (12, 16))
#endif
#if WT_VARIANT == 1122122
WT_ALBEDO_LAYER_3(3, (c10, c105), (c11, c106), (c12, c107), (c13, c236), (5, 7), (6, 8), (7, 9), (8, 14))
#endif

// Additional material tuples used by the Mythic maps.
#if WT_VARIANT == 1000001
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 1), (2, 2), (3, 3))
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 4), (5, 5), (6, 6))
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 7), (8, 8), (9, 9))
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 14), (11, 15), (12, 16))
#endif

#if WT_VARIANT == 1010111
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 2), (2, 3), (3, 4))
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 5), (5, 6), (6, 7))
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 8), (8, 9), (9, 14))
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 15), (11, 16), (12, 17))
#endif

#if WT_VARIANT == 1010220
WT_ALBEDO_COMMON_1((c0, c0), (c1, c0), (c2, c98), (0, 0))
WT_ALBEDO_LAYER_3(0, (c3, c99), (c4, c234), (c5, c235), (c6, c100), (1, 0), (2, 2), (3, 3), (4, 4))
#endif

#if WT_VARIANT == 1011000
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
WT_ALBEDO_LAYER_3(0, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 2), (2, 3), (3, 4), (4, 5))
WT_ALBEDO_LAYER_3(1, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 6), (6, 7), (7, 8), (8, 9))
WT_ALBEDO_LAYER_3(2, (c11, c106), (c12, c107), (c13, c236), (c14, c237), (9, 14), (10, 15), (11, 16), (12, 17))
#endif

#if WT_VARIANT == 1011120
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
WT_ALBEDO_LAYER_3(0, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (1, 2), (2, 3), (3, 4), (4, 5))
WT_ALBEDO_LAYER_3(1, (c7, c102), (c8, c103), (c9, c104), (c10, c105), (5, 6), (6, 7), (7, 8), (8, 9))
#endif

#if WT_VARIANT == 1021112
WT_ALBEDO_COMMON_1((c0, c0), (c1, c98), (c2, c99), (0, 0))
WT_ALBEDO_LAYER_4(0, (c3, c234), (c4, c235), (c5, c100), (1, 3), (2, 4), (3, 5))
WT_ALBEDO_LAYER_4(1, (c6, c101), (c7, c102), (c8, c103), (4, 6), (5, 7), (6, 8))
WT_ALBEDO_LAYER_4(2, (c9, c104), (c10, c105), (c11, c106), (7, 9), (8, 14), (9, 15))
WT_ALBEDO_LAYER_4(3, (c12, c107), (c13, c236), (c14, c237), (10, 16), (11, 17), (12, 18))
#endif

#undef WT_ALBEDO_COMMON_1
#undef WT_ALBEDO_COMMON_2
#undef WT_ALBEDO_LAYER_3
#undef WT_ALBEDO_LAYER_4
