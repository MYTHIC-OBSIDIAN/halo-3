// Register pairs are (PC material row or texture index, Xenos register).
#define WT_SURFACE_ANIMATION_1(r0, r1, r2, r3, r4) \
    WT_P(wave_displacement_array_xform, r0) \
    WT_P(time_warp, r1) \
    WT_P(wave_slope_array_xform, r2) \
    WT_P(time_warp_aux, r3) \
    WT_ARRAY(wave_slope_array, r4)
#define WT_SURFACE_FOAM_2(r0, r1, r2, r3) \
    WT_P(foam_texture_xform, r0) \
    WT_P(foam_texture_detail_xform, r1) \
    WT_T2(foam_texture, r2) \
    WT_T2(foam_texture_detail, r3)
#define WT_SURFACE_FOAM_3(r0, r1, r2, r3, r4) \
    WT_P(foam_texture_xform, r0) \
    WT_P(foam_texture_detail_xform, r1) \
    WT_T2(global_shape_texture, r2) \
    WT_T2(foam_texture, r3) \
    WT_T2(foam_texture_detail, r4)
#define WT_SURFACE_FOAM_4(r0, r1, r2, r3, r4, r5, r6) \
    WT_P(foam_texture_xform, r0) \
    WT_P(foam_texture_detail_xform, r1) \
    WT_P(foam_height, r2) \
    WT_P(foam_pow, r3) \
    WT_T2(global_shape_texture, r4) \
    WT_T2(foam_texture, r5) \
    WT_T2(foam_texture_detail, r6)
#define WT_SURFACE_FOAM_5(r0, r1, r2, r3, r4, r5) \
    WT_P(foam_texture_xform, r0) \
    WT_P(foam_texture_detail_xform, r1) \
    WT_P(foam_height, r2) \
    WT_P(foam_pow, r3) \
    WT_T2(foam_texture, r4) \
    WT_T2(foam_texture_detail, r5)
#define WT_SURFACE_SLOPE_6(r0, r1, r2, r3, r4, r5) \
    WT_P(slope_range_x, r0) \
    WT_P(slope_range_y, r1) \
    WT_P(detail_slope_scale_x, r2) \
    WT_P(detail_slope_scale_y, r3) \
    WT_P(detail_slope_scale_z, r4) \
    WT_P(detail_slope_steepness, r5)
#define WT_SURFACE_OPTICS_7(r0, r1, r2, r3, r4, r5, r6, r7, r8) \
    WT_P(refraction_texcoord_shift, r0) \
    WT_P(refraction_extinct_distance, r1) \
    WT_P(minimal_wave_disturbance, r2) \
    WT_P(refraction_depth_dominant_ratio, r3) \
    WT_P(reflection_coefficient, r4) \
    WT_P(sunspot_cut, r5) \
    WT_P(shadow_intensity_mark, r6) \
    WT_P(fresnel_coefficient, r7) \
    WT_CUBE(environment_map, r8)
#define WT_SURFACE_OPTICS_8(r0, r1, r2, r3, r4, r5, r6, r7) \
    WT_P(refraction_texcoord_shift, r0) \
    WT_P(refraction_extinct_distance, r1) \
    WT_P(refraction_depth_dominant_ratio, r2) \
    WT_P(reflection_coefficient, r3) \
    WT_P(sunspot_cut, r4) \
    WT_P(shadow_intensity_mark, r5) \
    WT_P(fresnel_coefficient, r6) \
    WT_CUBE(environment_map, r7)
#define WT_SURFACE_COLOR_9(r0, r1, r2, r3, r4) \
    WT_P(water_color_pure, r0) \
    WT_P(water_diffuse, r1) \
    WT_P(water_murkiness, r2) \
    WT_BOOL(no_dynamic_lights, r3) \
    WT_P(bankalpha_infuence_depth, r4)
#define WT_SURFACE_COLOR_10(r0, r1, r2, r3, r4) \
    WT_P(watercolor_coefficient, r0) \
    WT_P(water_diffuse, r1) \
    WT_P(water_murkiness, r2) \
    WT_BOOL(no_dynamic_lights, r3) \
    WT_T2(watercolor_texture, r4)
#define WT_SURFACE_COLOR_11(r0, r1, r2, r3, r4, r5) \
    WT_P(watercolor_coefficient, r0) \
    WT_P(water_diffuse, r1) \
    WT_P(water_murkiness, r2) \
    WT_BOOL(no_dynamic_lights, r3) \
    WT_P(bankalpha_infuence_depth, r4) \
    WT_T2(watercolor_texture, r5)
#define WT_SURFACE_COLOR_12(r0, r1, r2, r3, r4) \
    WT_P(water_color_pure, r0) \
    WT_P(water_diffuse, r1) \
    WT_P(water_murkiness, r2) \
    WT_BOOL(no_dynamic_lights, r3) \
    WT_T2(watercolor_texture, r4)
#define WT_SURFACE_COLOR_13(r0, r1, r2, r3) \
    WT_P(water_color_pure, r0) \
    WT_P(water_diffuse, r1) \
    WT_P(water_murkiness, r2) \
    WT_BOOL(no_dynamic_lights, r3)
#define WT_SURFACE_BUMP_14(r0, r1, r2, r3) \
    WT_P(bump_map_xform, r0) \
    WT_P(bump_detail_map_xform, r1) \
    WT_T2(bump_map, r2) \
    WT_T2(bump_detail_map, r3)

#if WT_WAVE == 0
WT_SURFACE_ANIMATION_1((c0, c13), (c1, c98), (c2, c99), (c3, c11), (0, 2))
#endif
#if WT_VARIANT == 100110000 || \
    WT_VARIANT == 100111000 || \
    WT_VARIANT == 100111020
WT_SURFACE_FOAM_2((c4, c100), (c5, c101), (2, 4), (3, 5))
#endif
#if WT_VARIANT == 100110012 || \
    WT_VARIANT == 100111012
WT_SURFACE_FOAM_3((c4, c100), (c5, c101), (1, 3), (3, 5), (4, 6))
#endif
#if WT_VARIANT == 101112012
WT_SURFACE_FOAM_3((c4, c100), (c5, c101), (2, 4), (4, 6), (5, 7))
#endif
#if WT_FOAM == 3
WT_SURFACE_FOAM_4((c4, c100), (c5, c101), (c6, c102), (c7, c103), (2, 4), (4, 6), (5, 7))
#endif
#if WT_VARIANT == 100110001 || \
    WT_VARIANT == 100111001 || \
    WT_VARIANT == 100111021
WT_SURFACE_FOAM_5((c4, c100), (c5, c101), (c6, c102), (c7, c103), (2, 4), (3, 5))
#endif
#if WT_VARIANT == 101112021
WT_SURFACE_FOAM_5((c4, c100), (c5, c101), (c6, c102), (c7, c103), (3, 5), (4, 6))
#endif
#if WT_WAVE == 2
WT_SURFACE_FOAM_2((c0, c13), (c1, c98), (1, 3), (2, 4))
#endif
#if WT_VARIANT == 100110000 || \
    WT_VARIANT == 100110012 || \
    WT_VARIANT == 100111000 || \
    WT_VARIANT == 100111012 || \
    WT_VARIANT == 100111020 || \
    WT_VARIANT == 101112012
WT_SURFACE_SLOPE_6((c6, c102), (c7, c103), (c8, c104), (c9, c105), (c10, c106), (c11, c107))
#endif
#if WT_FOAM == 1 || WT_FOAM == 3
WT_SURFACE_SLOPE_6((c8, c104), (c9, c105), (c10, c106), (c11, c107), (c12, c209), (c13, c208))
#endif
#if WT_VARIANT == 100110000 || \
    WT_VARIANT == 100111000 || \
    WT_VARIANT == 100111020
WT_SURFACE_OPTICS_7((c12, c209), (c13, c208), (c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (1, 3))
#endif
#if WT_VARIANT == 100110012 || \
    WT_VARIANT == 100111012
WT_SURFACE_OPTICS_7((c12, c209), (c13, c208), (c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (2, 4))
#endif
#if WT_VARIANT == 101112012
WT_SURFACE_OPTICS_7((c12, c209), (c13, c208), (c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (3, 5))
#endif
#if WT_FOAM == 3
WT_SURFACE_OPTICS_7((c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (c20, c116), (c21, c117), (3, 5))
#endif
#if WT_VARIANT == 100110001 || \
    WT_VARIANT == 100111001 || \
    WT_VARIANT == 100111021
WT_SURFACE_OPTICS_7((c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (c20, c116), (c21, c117), (1, 3))
#endif
#if WT_VARIANT == 101112021
WT_SURFACE_OPTICS_7((c14, c222), (c15, c223), (c16, c112), (c17, c113), (c18, c114), (c19, c115), (c20, c116), (c21, c117), (2, 4))
#endif
#if WT_WAVE == 2
WT_SURFACE_OPTICS_8((c2, c99), (c3, c11), (c4, c100), (c5, c101), (c6, c102), (c7, c103), (c8, c104), (0, 2))
#endif
#if WT_VARIANT == 100111000 || \
    WT_VARIANT == 100111012 || \
    WT_VARIANT == 100111020
WT_SURFACE_COLOR_9((c20, c116), (c21, c117), (c22, c118), (c23, b1), (c24, c119))
#endif
#if WT_VARIANT == 101112012
WT_SURFACE_COLOR_10((c20, c116), (c21, c117), (c22, c118), (c23, b1), (1, 3))
#endif
#if WT_VARIANT == 101111013
WT_SURFACE_COLOR_11((c22, c118), (c23, c119), (c24, c120), (c25, b1), (c26, c121), (1, 3))
#endif
#if WT_VARIANT == 100112023
WT_SURFACE_COLOR_12((c22, c118), (c23, c119), (c24, c120), (c25, b1), (1, 3))
#endif
#if WT_VARIANT == 100111001 || \
    WT_VARIANT == 100111021
WT_SURFACE_COLOR_9((c22, c118), (c23, c119), (c24, c120), (c25, b1), (c26, c121))
#endif
#if WT_VARIANT == 101112013 || \
    WT_VARIANT == 101112021 || \
    WT_VARIANT == 101112023
WT_SURFACE_COLOR_10((c22, c118), (c23, c119), (c24, c120), (c25, b1), (1, 3))
#endif
#if WT_VARIANT == 100110000 || \
    WT_VARIANT == 100110012
WT_SURFACE_COLOR_13((c20, c116), (c21, c117), (c22, c118), (c23, b1))
#endif
#if WT_WAVE == 2
WT_SURFACE_COLOR_9((c9, c105), (c10, c106), (c11, c107), (c12, b1), (c13, c209))
#endif
#if WT_VARIANT == 100110001
WT_SURFACE_COLOR_13((c22, c118), (c23, c119), (c24, c120), (c25, b1))
#endif
#if WT_WAVE == 2
WT_SURFACE_BUMP_14((c14, c208), (c15, c222), (3, 5), (4, 6))
#endif

#undef WT_SURFACE_ANIMATION_1
#undef WT_SURFACE_FOAM_2
#undef WT_SURFACE_FOAM_3
#undef WT_SURFACE_FOAM_4
#undef WT_SURFACE_FOAM_5
#undef WT_SURFACE_SLOPE_6
#undef WT_SURFACE_OPTICS_7
#undef WT_SURFACE_OPTICS_8
#undef WT_SURFACE_COLOR_9
#undef WT_SURFACE_COLOR_10
#undef WT_SURFACE_COLOR_11
#undef WT_SURFACE_COLOR_12
#undef WT_SURFACE_COLOR_13
#undef WT_SURFACE_BUMP_14
