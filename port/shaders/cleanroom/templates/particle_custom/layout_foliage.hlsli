// Specialized material constants and textures. Columns are PC and Xenos registers.
CR_BEGIN_MATERIAL
CR_VALUE(albedo_color, 0, c98)
CR_VALUE(base_map_xform, 1, c99)
CR_VALUE(detail_map_xform, 2, c234)
CR_PC_VALUE(debug_tint, 3)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_VALUE(bump_map_xform, 4, c235)
#endif
#if CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_FLAG(no_dynamic_lights, 5, b1)
#endif
CR_END_MATERIAL

CR_IMAGE(base_map, 0, 0)
CR_IMAGE(detail_map, 1, 1)
#if CR_ALBEDO || CR_DYNAMIC || CR_LIGHTMAP || CR_QUADRATIC || CR_VERTEX_PROBE
CR_IMAGE(bump_map, 2, 2)
#endif
#if CR_DYNAMIC
CR_SHADOW(shadow_depth_map_1, 3, 3)
CR_IMAGE(dynamic_light_gel_texture, 4, 4)
#endif
