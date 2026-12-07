// Specialized material constants and textures. Columns are PC and Xenos registers.
CR_BEGIN_MATERIAL
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_FLAG(no_dynamic_lights, 0, b1)
CR_VALUE(alpha_test_map_xform, 1, c98)
CR_VALUE(multiply_map_xform, 2, c99)
#endif
#if CR_DYNAMIC || CR_VERTEX_COLOR
CR_VALUE(alpha_test_map_xform, 0, c98)
CR_VALUE(multiply_map_xform, 1, c99)
#endif
#if CR_ALBEDO
CR_VALUE(albedo_color, 0, c98)
CR_VALUE(base_map_xform, 1, c99)
CR_VALUE(detail_map_xform, 2, c234)
CR_PC_VALUE(debug_tint, 3)
CR_VALUE(bump_map_xform, 4, c235)
CR_VALUE(alpha_test_map_xform, 5, c100)
CR_VALUE(multiply_map_xform, 6, c101)
#endif
CR_END_MATERIAL

#if CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_COLOR || CR_VERTEX_PROBE
CR_IMAGE(alpha_test_map, 0, 0)
CR_IMAGE(multiply_map, 1, 1)
#endif
#if CR_ALBEDO
CR_IMAGE(base_map, 0, 0)
CR_IMAGE(detail_map, 1, 1)
CR_IMAGE(bump_map, 2, 2)
CR_IMAGE(alpha_test_map, 3, 3)
CR_IMAGE(multiply_map, 4, 4)
#endif
#if CR_DYNAMIC
CR_SHADOW(shadow_depth_map_1, 2, 2)
CR_IMAGE(dynamic_light_gel_texture, 3, 3)
#endif
