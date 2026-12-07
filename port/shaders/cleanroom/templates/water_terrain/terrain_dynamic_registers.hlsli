// Register pairs are (PC material row or texture index, Xenos register).
#define WT_DYNAMIC_COMMON_1(r0, r1) \
    WT_SHADOW(shadow_depth_map_1, r0) \
    WT_T2(dynamic_light_gel_texture, r1)
#define WT_DYNAMIC_COMMON_2(r0, r1, r2, r3) \
    WT_P(blend_map_xform, r0) \
    WT_SHADOW(shadow_depth_map_1, r1) \
    WT_T2(blend_map, r2) \
    WT_T2(dynamic_light_gel_texture, r3)
#define WT_DYNAMIC_COMMON_3(r0, r1, r2, r3, r4, r5, r6) \
    WT_P(blend_map_xform, r0) \
    WT_P(dynamic_material, r1) \
    WT_P(transition_sharpness, r2) \
    WT_P(transition_threshold, r3) \
    WT_SHADOW(shadow_depth_map_1, r4) \
    WT_T2(blend_map, r5) \
    WT_T2(dynamic_light_gel_texture, r6)
#define WT_DYNAMIC_LAYER_4(i, r0, r1, r2, r3, r4, r5, r6) \
    WT_P(diffuse_coefficient_m_##i, r0) \
    WT_P(specular_coefficient_m_##i, r1) \
    WT_P(specular_power_m_##i, r2) \
    WT_P(specular_tint_m_##i, r3) \
    WT_P(fresnel_curve_steepness_m_##i, r4) \
    WT_P(analytical_specular_contribution_m_##i, r5) \
    WT_P(albedo_specular_tint_blend_m_##i, r6)

#if WT_VARIANT == 1000000 || \
    WT_VARIANT == 1000020
WT_DYNAMIC_COMMON_1((0, 0), (1, 1))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1000010 || \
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
    WT_VARIANT == 1002002
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 1), (2, 2))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1011210
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 2), (2, 3))
#endif
#if WT_VARIANT == 1011220
WT_DYNAMIC_COMMON_2((c0, c0), (0, 0), (1, 0), (2, 2))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021002 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 3), (2, 4))
#endif
#if WT_VARIANT == 1022120
WT_DYNAMIC_COMMON_2((c0, c0), (0, 0), (1, 0), (2, 3))
#endif
#if WT_VARIANT == 1110010
WT_DYNAMIC_COMMON_3((c0, c98), (c1, c99), (c2, c234), (c3, c235), (0, 0), (1, 2), (2, 3))
#endif
#if WT_VARIANT == 1101012
WT_DYNAMIC_COMMON_3((c0, c98), (c1, c99), (c2, c234), (c3, c235), (0, 0), (1, 1), (2, 2))
#endif
#if WT_VARIANT == 1122122
WT_DYNAMIC_COMMON_3((c0, c98), (c1, c99), (c2, c234), (c3, c235), (0, 0), (1, 3), (2, 4))
#endif
#if WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1001120 || \
    WT_VARIANT == 1001201 || \
    WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1011210 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021002 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_DYNAMIC_LAYER_4(0, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
#endif
#if WT_VARIANT == 1011220
WT_DYNAMIC_LAYER_4(0, (c1, c98), (c2, c99), (c3, c234), (c4, c235), (c5, c100), (c6, c101), (c7, c102))
#endif
#if WT_VARIANT == 1101012
WT_DYNAMIC_LAYER_4(0, (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
#endif
#if WT_VARIANT == 1000100 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1000120 || \
    WT_VARIANT == 1020100
WT_DYNAMIC_LAYER_4(1, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
#endif
#if WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1001120 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_DYNAMIC_LAYER_4(1, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif
#if WT_VARIANT == 1022120
WT_DYNAMIC_LAYER_4(1, (c1, c98), (c2, c99), (c3, c234), (c4, c235), (c5, c100), (c6, c101), (c7, c102))
#endif
#if WT_VARIANT == 1122122
WT_DYNAMIC_LAYER_4(1, (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
#endif
#if WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011210 || \
    WT_VARIANT == 1021010
WT_DYNAMIC_LAYER_4(2, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif
#if WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1021110
WT_DYNAMIC_LAYER_4(2, (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245))
#endif
#if WT_VARIANT == 1110010
WT_DYNAMIC_LAYER_4(2, (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
#endif
#if WT_VARIANT == 1101012
WT_DYNAMIC_LAYER_4(2, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241))
#endif
#if WT_VARIANT == 1000010
WT_DYNAMIC_LAYER_4(2, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
#endif
#if WT_VARIANT == 1001022 || \
    WT_VARIANT == 1021002
WT_DYNAMIC_LAYER_4(3, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif
#if WT_VARIANT == 1000112
WT_DYNAMIC_LAYER_4(3, (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245))
#endif
#if WT_VARIANT == 1001112 || \
    WT_VARIANT == 1011112
WT_DYNAMIC_LAYER_4(3, (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251), (c28, c252))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1002002 || \
    WT_VARIANT == 1020002
WT_DYNAMIC_LAYER_4(3, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
#endif
#if WT_VARIANT == 1101012
WT_DYNAMIC_LAYER_4(3, (c18, c242), (c19, c243), (c20, c244), (c21, c245), (c22, c246), (c23, c247), (c24, c248))
#endif
#if WT_VARIANT == 1122122
WT_DYNAMIC_LAYER_4(3, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241))
#endif

// Additional material tuples used by the Mythic maps.
#if WT_VARIANT == 1000001
WT_DYNAMIC_COMMON_1((0, 0), (1, 1))
#endif

#if WT_VARIANT == 1010111
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 2), (2, 3))
WT_DYNAMIC_LAYER_4(1, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
WT_DYNAMIC_LAYER_4(2, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif

#if WT_VARIANT == 1010220
WT_DYNAMIC_COMMON_1((0, 0), (1, 2))
#endif

#if WT_VARIANT == 1011000
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 2), (2, 3))
WT_DYNAMIC_LAYER_4(0, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
#endif

#if WT_VARIANT == 1011120
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 2), (2, 3))
WT_DYNAMIC_LAYER_4(0, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
WT_DYNAMIC_LAYER_4(1, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif

#if WT_VARIANT == 1021112
WT_DYNAMIC_COMMON_2((c0, c98), (0, 0), (1, 3), (2, 4))
WT_DYNAMIC_LAYER_4(0, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103))
WT_DYNAMIC_LAYER_4(1, (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
WT_DYNAMIC_LAYER_4(2, (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245))
WT_DYNAMIC_LAYER_4(3, (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251), (c28, c252))
#endif

#undef WT_DYNAMIC_COMMON_1
#undef WT_DYNAMIC_COMMON_2
#undef WT_DYNAMIC_COMMON_3
#undef WT_DYNAMIC_LAYER_4
