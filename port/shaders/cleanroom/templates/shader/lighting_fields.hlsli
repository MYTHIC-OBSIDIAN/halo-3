// External material data, in b10 packing order within the lighting model.
#if category_specular_mask == 2 || category_specular_mask == 3
SC_MAP(specular_mask_texture)
#endif
#if category_material_model == 1 || category_material_model == 2 || category_material_model == 6 || (SC_STATIC && (category_material_model == 5 || category_material_model == 7))
SC_FIELD(diffuse_coefficient)
#endif
#if category_material_model == 1 || category_material_model == 2 || (SC_STATIC && (category_material_model == 5 || category_material_model == 7))
SC_FIELD(specular_coefficient)
#if SC_STATIC
SC_FIELD(area_specular_contribution)
#endif
SC_FIELD(analytical_specular_contribution)
#if SC_STATIC && category_material_model != 5
SC_FIELD(environment_map_specular_contribution)
#endif
#endif
#if category_material_model == 1
SC_MAP(material_texture)
CR_BOOL(use_material_texture)
#endif
#if SC_STATIC && (category_material_model == 1 || category_material_model == 2 || category_material_model == 7)
CR_BOOL(order3_area_specular)
#endif
#if SC_STATIC && category_material_model != 4
CR_BOOL(no_dynamic_lights)
#endif

#if category_material_model == 1
SC_FIELD(fresnel_color)
SC_FIELD(roughness)
SC_FIELD(albedo_blend)
SC_FIELD(specular_tint)
#if SC_STATIC
SC_FIELD(analytical_anti_shadow_control)
SC_TEXTURE(g_sampler_cc0236)
SC_TEXTURE(g_sampler_dd0236)
SC_TEXTURE(g_sampler_c78d78)
#endif
#elif category_material_model == 2
SC_FIELD(normal_specular_power)
SC_FIELD(normal_specular_tint)
SC_FIELD(glancing_specular_power)
SC_FIELD(glancing_specular_tint)
SC_FIELD(fresnel_curve_steepness)
SC_FIELD(albedo_specular_tint_blend)
#if SC_STATIC
SC_FIELD(analytical_anti_shadow_control)
#endif
#elif SC_STATIC && category_material_model == 5
SC_FIELD(fresnel_coefficient)
SC_FIELD(fresnel_curve_steepness)
SC_FIELD(fresnel_curve_bias)
SC_FIELD(roughness)
#elif SC_STATIC && category_material_model == 7
SC_FIELD(roughness)
SC_FIELD(specular_tint)
#elif category_material_model == 6
SC_FIELD(diffuse_tint)
#if SC_STATIC
SC_FIELD(area_specular_coefficient)
#endif
SC_FIELD(analytical_specular_coefficient)
SC_FIELD(specular_tint)
SC_FIELD(specular_power)
SC_TEXTURE(specular_map)
#if SC_STATIC
SC_FIELD(environment_map_coefficient)
SC_FIELD(environment_map_tint)
SC_FIELD(rim_coefficient)
SC_FIELD(rim_tint)
SC_FIELD(rim_power)
SC_FIELD(rim_start)
SC_FIELD(rim_maps_transition_ratio)
SC_FIELD(ambient_coefficient)
SC_FIELD(ambient_tint)
#endif
SC_TEXTURE(occlusion_parameter_map)
SC_FIELD(subsurface_coefficient)
SC_FIELD(subsurface_tint)
SC_FIELD(subsurface_propagation_bias)
SC_FIELD(subsurface_normal_detail)
SC_TEXTURE(subsurface_map)
#if SC_STATIC
SC_FIELD(transparence_coefficient)
SC_FIELD(transparence_tint)
SC_FIELD(transparence_normal_bias)
SC_FIELD(transparence_normal_detail)
SC_TEXTURE(transparence_map)
#endif
SC_FIELD(final_tint)
#endif
#if SC_DYNAMIC || CR_PASS == 11
CR_SHADOW(shadow_depth_map_1)
#if SC_DYNAMIC
SC_TEXTURE(dynamic_light_gel_texture)
#endif
#endif
