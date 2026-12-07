// Specialized material constants and textures. Columns are PC and Xenos registers.
CR_BEGIN_MATERIAL
#if CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(diffuse_coefficient, 0, c98)
CR_VALUE(specular_coefficient, 1, c99)
#endif
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(area_specular_contribution, 2, c234)
CR_VALUE(analytical_specular_contribution, 3, c235)
#endif
#if CR_LIGHTMAP || CR_VERTEX_PROBE
CR_FLAG(no_dynamic_lights, 4, b1)
CR_VALUE(normal_specular_power, 5, c100)
CR_VALUE(normal_specular_tint, 6, c101)
CR_VALUE(glancing_specular_power, 7, c102)
CR_VALUE(glancing_specular_tint, 8, c103)
CR_VALUE(fresnel_curve_steepness, 9, c104)
CR_VALUE(albedo_specular_tint_blend, 10, c105)
CR_VALUE(analytical_anti_shadow_control, 11, c106)
CR_VALUE(alpha_test_map_xform, 12, c107)
CR_VALUE(multiply_map_xform, 13, c236)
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
#if CR_DYNAMIC
CR_VALUE(analytical_specular_contribution, 2, c234)
CR_VALUE(normal_specular_power, 3, c235)
CR_VALUE(normal_specular_tint, 4, c100)
CR_VALUE(glancing_specular_power, 5, c101)
CR_VALUE(glancing_specular_tint, 6, c102)
CR_VALUE(fresnel_curve_steepness, 7, c103)
CR_VALUE(albedo_specular_tint_blend, 8, c104)
CR_VALUE(alpha_test_map_xform, 9, c105)
CR_VALUE(multiply_map_xform, 10, c106)
#endif
#if CR_QUADRATIC
CR_FLAG(order3_area_specular, 4, b1)
CR_FLAG(no_dynamic_lights, 5, b2)
CR_VALUE(normal_specular_power, 6, c100)
CR_VALUE(normal_specular_tint, 7, c101)
CR_VALUE(glancing_specular_power, 8, c102)
CR_VALUE(glancing_specular_tint, 9, c103)
CR_VALUE(fresnel_curve_steepness, 10, c104)
CR_VALUE(albedo_specular_tint_blend, 11, c105)
CR_VALUE(analytical_anti_shadow_control, 12, c106)
CR_VALUE(alpha_test_map_xform, 13, c107)
CR_VALUE(multiply_map_xform, 14, c236)
#endif
#if CR_VERTEX_COLOR
CR_VALUE(alpha_test_map_xform, 0, c98)
CR_VALUE(multiply_map_xform, 1, c99)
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
