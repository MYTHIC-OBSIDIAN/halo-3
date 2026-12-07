// Specialized material constants and textures. Columns are PC and Xenos registers.
CR_BEGIN_MATERIAL
CR_PC_VALUE(debug_tint, 0)
CR_VALUE(waterfall_base_mask_xform, 1, c98)
CR_VALUE(waterfall_layer0_xform, 2, c99)
CR_VALUE(waterfall_layer1_xform, 3, c234)
CR_VALUE(waterfall_layer2_xform, 4, c235)
CR_VALUE(transparency_frothy_weight, 5, c100)
CR_VALUE(transparency_base_weight, 6, c101)
CR_VALUE(transparency_bias, 7, c102)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(bump_map_xform, 8, c103)
CR_VALUE(bump_detail_map_xform, 9, c104)
#endif
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(self_illum_intensity, 10, c105)
CR_VALUE(self_illum_map_xform, 11, c106)
CR_VALUE(self_illum_color, 12, c107)
CR_VALUE(specular_mask_texture_xform, 13, c236)
CR_VALUE(diffuse_coefficient, 14, c237)
CR_VALUE(specular_coefficient, 15, c238)
CR_VALUE(area_specular_contribution, 16, c239)
CR_VALUE(analytical_specular_contribution, 17, c240)
#endif
#if CR_LIGHTMAP || CR_VERTEX_PROBE
CR_FLAG(no_dynamic_lights, 18, b1)
CR_VALUE(normal_specular_power, 19, c241)
CR_VALUE(normal_specular_tint, 20, c242)
CR_VALUE(glancing_specular_power, 21, c243)
CR_VALUE(glancing_specular_tint, 22, c244)
CR_VALUE(fresnel_curve_steepness, 23, c245)
CR_VALUE(albedo_specular_tint_blend, 24, c246)
CR_VALUE(analytical_anti_shadow_control, 25, c247)
#endif
#if CR_DYNAMIC
CR_VALUE(specular_mask_texture_xform, 10, c105)
CR_VALUE(diffuse_coefficient, 11, c106)
CR_VALUE(specular_coefficient, 12, c107)
CR_VALUE(analytical_specular_contribution, 13, c236)
CR_VALUE(normal_specular_power, 14, c237)
CR_VALUE(normal_specular_tint, 15, c238)
CR_VALUE(glancing_specular_power, 16, c239)
CR_VALUE(glancing_specular_tint, 17, c240)
CR_VALUE(fresnel_curve_steepness, 18, c241)
CR_VALUE(albedo_specular_tint_blend, 19, c242)
#endif
#if CR_QUADRATIC
CR_FLAG(order3_area_specular, 18, b1)
CR_FLAG(no_dynamic_lights, 19, b2)
CR_VALUE(normal_specular_power, 20, c241)
CR_VALUE(normal_specular_tint, 21, c242)
CR_VALUE(glancing_specular_power, 22, c243)
CR_VALUE(glancing_specular_tint, 23, c244)
CR_VALUE(fresnel_curve_steepness, 24, c245)
CR_VALUE(albedo_specular_tint_blend, 25, c246)
CR_VALUE(analytical_anti_shadow_control, 26, c247)
#endif
#if CR_VERTEX_COLOR
CR_VALUE(self_illum_intensity, 8, c103)
CR_VALUE(self_illum_map_xform, 9, c104)
CR_VALUE(self_illum_color, 10, c105)
#endif
CR_END_MATERIAL

CR_IMAGE(waterfall_base_mask, 0, 0)
CR_IMAGE(waterfall_layer0, 1, 1)
CR_IMAGE(waterfall_layer1, 2, 2)
CR_IMAGE(waterfall_layer2, 3, 3)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_IMAGE(bump_map, 4, 4)
CR_IMAGE(bump_detail_map, 5, 5)
#endif
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_IMAGE(self_illum_map, 6, 6)
CR_IMAGE(specular_mask_texture, 7, 7)
#endif
#if CR_DYNAMIC
CR_IMAGE(specular_mask_texture, 6, 6)
CR_SHADOW(shadow_depth_map_1, 7, 7)
CR_IMAGE(dynamic_light_gel_texture, 8, 8)
#endif
#if CR_VERTEX_COLOR
CR_IMAGE(self_illum_map, 4, 4)
#endif
