// Specialized material constants and textures. Columns are PC and Xenos registers.
CR_BEGIN_MATERIAL
CR_VALUE(base_map_xform, 0, c98)
CR_VALUE(detail_map_xform, 1, c99)
CR_PC_VALUE(debug_tint, 2)
CR_VALUE(detail_map2_xform, 3, c234)
CR_VALUE(detail_map_overlay_xform, 4, c235)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(bump_map_xform, 5, c100)
CR_VALUE(bump_detail_map_xform, 6, c101)
#endif
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_FLAG(no_dynamic_lights, 7, b1)
CR_VALUE(alpha_test_map_xform, 8, c102)
CR_VALUE(multiply_map_xform, 9, c103)
#endif
#if CR_ALBEDO || CR_DYNAMIC
CR_VALUE(alpha_test_map_xform, 7, c102)
CR_VALUE(multiply_map_xform, 8, c103)
#endif
#if CR_VERTEX_COLOR
CR_VALUE(alpha_test_map_xform, 5, c100)
CR_VALUE(multiply_map_xform, 6, c101)
#endif
CR_END_MATERIAL

CR_IMAGE(base_map, 0, 0)
CR_IMAGE(detail_map, 1, 1)
CR_IMAGE(detail_map2, 2, 2)
CR_IMAGE(detail_map_overlay, 3, 3)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_IMAGE(bump_map, 4, 4)
CR_IMAGE(bump_detail_map, 5, 5)
CR_IMAGE(alpha_test_map, 6, 6)
CR_IMAGE(multiply_map, 7, 7)
#endif
#if CR_DYNAMIC
CR_SHADOW(shadow_depth_map_1, 8, 8)
CR_IMAGE(dynamic_light_gel_texture, 9, 9)
#endif
#if CR_VERTEX_COLOR
CR_IMAGE(alpha_test_map, 4, 4)
CR_IMAGE(multiply_map, 5, 5)
#endif
