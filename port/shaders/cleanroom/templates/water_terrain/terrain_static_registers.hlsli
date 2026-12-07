// Register pairs are (PC material row or texture index, Xenos register).
#define WT_STATIC_COMMON_1(r0, r1) \
    WT_P(blend_map_xform, r0) \
    WT_T2(blend_map, r1)
#define WT_STATIC_COMMON_2(r0, r1, r2, r3) \
    WT_P(env_tint_color, r0) \
    WT_P(blend_map_xform, r1) \
    WT_CUBE(environment_map, r2) \
    WT_T2(blend_map, r3)
#define WT_STATIC_COMMON_3(r0, r1, r2, r3, r4, r5) \
    WT_P(env_tint_color, r0) \
    WT_P(env_roughness_scale, r1) \
    WT_P(blend_map_xform, r2) \
    WT_CUBE(dynamic_environment_map_0, r3) \
    WT_CUBE(dynamic_environment_map_1, r4) \
    WT_T2(blend_map, r5)
#define WT_STATIC_COMMON_4(r0, r1, r2, r3, r4, r5, r6) \
    WT_P(env_tint_color, r0) \
    WT_P(blend_map_xform, r1) \
    WT_P(dynamic_material, r2) \
    WT_P(transition_sharpness, r3) \
    WT_P(transition_threshold, r4) \
    WT_CUBE(environment_map, r5) \
    WT_T2(blend_map, r6)
#define WT_STATIC_COMMON_5(r0, r1, r2, r3, r4) \
    WT_P(blend_map_xform, r0) \
    WT_P(dynamic_material, r1) \
    WT_P(transition_sharpness, r2) \
    WT_P(transition_threshold, r3) \
    WT_T2(blend_map, r4)
#define WT_STATIC_COMMON_6(r0, r1, r2, r3, r4, r5, r6, r7, r8) \
    WT_P(env_tint_color, r0) \
    WT_P(env_roughness_scale, r1) \
    WT_P(blend_map_xform, r2) \
    WT_P(dynamic_material, r3) \
    WT_P(transition_sharpness, r4) \
    WT_P(transition_threshold, r5) \
    WT_CUBE(dynamic_environment_map_0, r6) \
    WT_CUBE(dynamic_environment_map_1, r7) \
    WT_T2(blend_map, r8)
#define WT_STATIC_LAYER_7(i, r0, r1, r2, r3, r4, r5, r6, r7) \
    WT_P(diffuse_coefficient_m_##i, r0) \
    WT_P(specular_coefficient_m_##i, r1) \
    WT_P(specular_power_m_##i, r2) \
    WT_P(specular_tint_m_##i, r3) \
    WT_P(fresnel_curve_steepness_m_##i, r4) \
    WT_P(area_specular_contribution_m_##i, r5) \
    WT_P(analytical_specular_contribution_m_##i, r6) \
    WT_P(albedo_specular_tint_blend_m_##i, r7)
#define WT_STATIC_LAYER_8(i, r0, r1, r2, r3, r4, r5, r6, r7, r8) \
    WT_P(diffuse_coefficient_m_##i, r0) \
    WT_P(specular_coefficient_m_##i, r1) \
    WT_P(specular_power_m_##i, r2) \
    WT_P(specular_tint_m_##i, r3) \
    WT_P(fresnel_curve_steepness_m_##i, r4) \
    WT_P(area_specular_contribution_m_##i, r5) \
    WT_P(analytical_specular_contribution_m_##i, r6) \
    WT_P(environment_specular_contribution_m_##i, r7) \
    WT_P(albedo_specular_tint_blend_m_##i, r8)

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
WT_STATIC_COMMON_1((c0, c98), (0, 0))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1011210
WT_STATIC_COMMON_2((c0, c98), (c1, c99), (0, 1), (1, 0))
#endif
#if WT_VARIANT == 1011220
WT_STATIC_COMMON_2((c0, c98), (c1, c0), (0, 1), (1, 0))
#endif
#if WT_VARIANT == 1020002 || \
    WT_VARIANT == 1020100 || \
    WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021002 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_STATIC_COMMON_3((c0, c98), (c1, c99), (c2, c234), (0, 1), (1, 2), (2, 0))
#endif
#if WT_VARIANT == 1022120
WT_STATIC_COMMON_3((c0, c98), (c1, c99), (c2, c0), (0, 1), (1, 2), (2, 0))
#endif
#if WT_VARIANT == 1110010
WT_STATIC_COMMON_4((c0, c98), (c1, c99), (c2, c234), (c3, c235), (c4, c100), (0, 1), (1, 0))
#endif
#if WT_VARIANT == 1101012
WT_STATIC_COMMON_5((c0, c98), (c1, c99), (c2, c234), (c3, c235), (0, 0))
#endif
#if WT_VARIANT == 1122122
WT_STATIC_COMMON_6((c0, c98), (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (0, 1), (1, 2), (2, 0))
#endif
#if WT_VARIANT == 1001000 || \
    WT_VARIANT == 1001010 || \
    WT_VARIANT == 1001022 || \
    WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1001120 || \
    WT_VARIANT == 1001201
WT_STATIC_LAYER_7(0, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011020 || \
    WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112 || \
    WT_VARIANT == 1011210
WT_STATIC_LAYER_8(0, (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
#endif
#if WT_VARIANT == 1011220
WT_STATIC_LAYER_8(0, (c2, c99), (c3, c234), (c4, c235), (c5, c100), (c6, c101), (c7, c102), (c8, c103), (c9, c104), (c10, c105))
#endif
#if WT_VARIANT == 1021000 || \
    WT_VARIANT == 1021002 || \
    WT_VARIANT == 1021010 || \
    WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_STATIC_LAYER_8(0, (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
#endif
#if WT_VARIANT == 1101012
WT_STATIC_LAYER_7(0, (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
#endif
#if WT_VARIANT == 1000100 || \
    WT_VARIANT == 1000101 || \
    WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1000120
WT_STATIC_LAYER_7(1, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104))
#endif
#if WT_VARIANT == 1001100 || \
    WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112 || \
    WT_VARIANT == 1001120
WT_STATIC_LAYER_7(1, (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240))
#endif
#if WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_STATIC_LAYER_8(1, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243))
#endif
#if WT_VARIANT == 1020100
WT_STATIC_LAYER_8(1, (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
#endif
#if WT_VARIANT == 1021100 || \
    WT_VARIANT == 1021110 || \
    WT_VARIANT == 1021120
WT_STATIC_LAYER_8(1, (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244))
#endif
#if WT_VARIANT == 1022120
WT_STATIC_LAYER_8(1, (c3, c234), (c4, c235), (c5, c100), (c6, c101), (c7, c102), (c8, c103), (c9, c104), (c10, c105), (c11, c106))
#endif
#if WT_VARIANT == 1122122
WT_STATIC_LAYER_8(1, (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238))
#endif
#if WT_VARIANT == 1000111 || \
    WT_VARIANT == 1000112 || \
    WT_VARIANT == 1001010
WT_STATIC_LAYER_7(2, (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240))
#endif
#if WT_VARIANT == 1001110 || \
    WT_VARIANT == 1001111 || \
    WT_VARIANT == 1001112
WT_STATIC_LAYER_7(2, (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245), (c22, c246), (c23, c247), (c24, c248))
#endif
#if WT_VARIANT == 1011010 || \
    WT_VARIANT == 1011210
WT_STATIC_LAYER_8(2, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243))
#endif
#if WT_VARIANT == 1011110 || \
    WT_VARIANT == 1011111 || \
    WT_VARIANT == 1011112
WT_STATIC_LAYER_8(2, (c20, c244), (c21, c245), (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251), (c28, c252))
#endif
#if WT_VARIANT == 1021010
WT_STATIC_LAYER_8(2, (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244))
#endif
#if WT_VARIANT == 1021110
WT_STATIC_LAYER_8(2, (c21, c245), (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251), (c28, c252), (c29, c253))
#endif
#if WT_VARIANT == 1110010
WT_STATIC_LAYER_8(2, (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237))
#endif
#if WT_VARIANT == 1101012
WT_STATIC_LAYER_7(2, (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243))
#endif
#if WT_VARIANT == 1000010
WT_STATIC_LAYER_7(2, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104))
#endif
#if WT_VARIANT == 1000112
WT_STATIC_LAYER_7(3, (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245), (c22, c246), (c23, c247), (c24, c248))
#endif
#if WT_VARIANT == 1001022
WT_STATIC_LAYER_7(3, (c9, c105), (c10, c106), (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240))
#endif
#if WT_VARIANT == 1001112
WT_STATIC_LAYER_7(3, (c25, c249), (c26, c250), (c27, c251), (c28, c252), (c29, c253), (c30, c254), (c31, c255), (c32, c209))
#endif
#if WT_VARIANT == 1000002 || \
    WT_VARIANT == 1002002
WT_STATIC_LAYER_7(3, (c1, c99), (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104))
#endif
#if WT_VARIANT == 1011112
WT_STATIC_LAYER_8(3, (c29, c253), (c30, c254), (c31, c255), (c32, c209), (c33, c208), (c34, c213), (c35, c214), (c36, c215), (c37, c112))
#endif
#if WT_VARIANT == 1020002
WT_STATIC_LAYER_8(3, (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
#endif
#if WT_VARIANT == 1021002
WT_STATIC_LAYER_8(3, (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244))
#endif
#if WT_VARIANT == 1101012
WT_STATIC_LAYER_7(3, (c20, c244), (c21, c245), (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251))
#endif
#if WT_VARIANT == 1122122
WT_STATIC_LAYER_8(3, (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244), (c21, c245), (c22, c246), (c23, c247))
#endif

// Additional material tuples used by the Mythic maps.
#if WT_VARIANT == 1010111
WT_STATIC_COMMON_2((c0, c98), (c1, c99), (0, 1), (1, 0))
WT_STATIC_LAYER_8(1, (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
WT_STATIC_LAYER_8(2, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243))
#endif

#if WT_VARIANT == 1011000
WT_STATIC_COMMON_2((c0, c98), (c1, c99), (0, 1), (1, 0))
WT_STATIC_LAYER_8(0, (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
#endif

#if WT_VARIANT == 1011120
WT_STATIC_COMMON_2((c0, c98), (c1, c99), (0, 1), (1, 0))
WT_STATIC_LAYER_8(0, (c2, c234), (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106))
WT_STATIC_LAYER_8(1, (c11, c107), (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243))
#endif

#if WT_VARIANT == 1021112
WT_STATIC_COMMON_3((c0, c98), (c1, c99), (c2, c234), (0, 1), (1, 2), (2, 0))
WT_STATIC_LAYER_8(0, (c3, c235), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
WT_STATIC_LAYER_8(1, (c12, c236), (c13, c237), (c14, c238), (c15, c239), (c16, c240), (c17, c241), (c18, c242), (c19, c243), (c20, c244))
WT_STATIC_LAYER_8(2, (c21, c245), (c22, c246), (c23, c247), (c24, c248), (c25, c249), (c26, c250), (c27, c251), (c28, c252), (c29, c253))
WT_STATIC_LAYER_8(3, (c30, c254), (c31, c255), (c32, c209), (c33, c208), (c34, c213), (c35, c214), (c36, c215), (c37, c112), (c38, c113))
#endif

#undef WT_STATIC_COMMON_1
#undef WT_STATIC_COMMON_2
#undef WT_STATIC_COMMON_3
#undef WT_STATIC_COMMON_4
#undef WT_STATIC_COMMON_5
#undef WT_STATIC_COMMON_6
#undef WT_STATIC_LAYER_7
#undef WT_STATIC_LAYER_8
