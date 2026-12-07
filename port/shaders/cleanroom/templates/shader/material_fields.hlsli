// Surface-owned XDK passes reserve the tag layout before stripping dead inputs.
#if defined(pc) || !defined(SC_MATERIAL_HLSLI)
#define SC_DECLARE(option) (option)
#else
#define SC_DECLARE(option) 1
#endif
// Expand once for constants and once for textures. Packed consumers use one
// float4 per field. XDK declarations can request the original field width.
#ifndef SC_TYPED_FIELD
#define SC_TYPED_FIELD(name,kind) SC_FIELD(name)
#define SC_PACKED_FIELDS_ONLY
#endif
#if SC_DECLARE(SC_ALBEDO)
#if category_albedo == 0 || category_albedo == 2 || category_albedo == 8
SC_TYPED_FIELD(albedo_color, float4)
#endif
#if category_albedo == 8
SC_TYPED_FIELD(albedo_color2, float4)
SC_TYPED_FIELD(albedo_color3, float4)
#endif
#if category_albedo != 2
SC_MAP(base_map)
SC_MAP(detail_map)
#endif
#if defined(pc) && !defined(SC_PORT_RETAIL)
SC_TYPED_FIELD(debug_tint, float4)
#endif
#if category_albedo == 1 || category_albedo == 5 || category_albedo == 6 || category_albedo == 7 || category_albedo == 9
SC_MAP(detail_map2)
#endif
#if category_albedo == 5
SC_MAP(detail_map3)
#endif
#if category_albedo == 3 || category_albedo == 4
SC_MAP(change_color_map)
#endif
#endif
#if (SC_DECLARE(SC_ALBEDO) && (category_albedo == 3 || category_albedo == 4)) || (SC_DECLARE(SC_EMISSIVE) && category_self_illumination == 7)
SC_TYPED_FIELD(primary_change_color, float3)
#endif
#if SC_DECLARE(SC_ALBEDO) && (category_albedo == 3 || category_albedo == 4)
SC_TYPED_FIELD(secondary_change_color, float3)
#if category_albedo == 4
SC_TYPED_FIELD(tertiary_change_color, float3)
SC_TYPED_FIELD(quaternary_change_color, float3)
#endif
#endif
#if SC_DECLARE(SC_ALBEDO) && category_albedo == 6
SC_MAP(detail_map_overlay)
#endif
#if SC_DECLARE(SC_ALBEDO) && category_albedo == 8
SC_MAP(color_mask_map)
SC_TYPED_FIELD(neutral_gray, float4)
#endif

#if SC_DECLARE(SC_PARALLAX) && category_parallax
SC_TYPED_FIELD(height_scale, float)
SC_MAP(height_map)
#if category_parallax == 3
SC_MAP(height_scale_map)
#endif
#endif
#if SC_DECLARE(SC_NORMAL) && category_bump_mapping
SC_MAP(bump_map)
#if category_bump_mapping == 2
SC_MAP(bump_detail_map)
#if defined(pc) && !defined(SC_PORT_RETAIL)
SC_TYPED_FIELD(bump_detail_coefficient, float)
#endif
#endif
#endif

#if SC_DECLARE(SC_EMISSIVE) && category_self_illumination
#if category_self_illumination != 6
SC_TYPED_FIELD(self_illum_intensity, float)
#endif
#if category_self_illumination != 3 && category_self_illumination != 4 && category_self_illumination != 6
SC_MAP(self_illum_map)
#endif
#if category_self_illumination != 2 && category_self_illumination != 3 && category_self_illumination != 6
SC_TYPED_FIELD(self_illum_color, float4)
#endif
#if category_self_illumination == 3
SC_TEXTURE(alpha_mask_map)
SC_TEXTURE(noise_map_a)
SC_TEXTURE(noise_map_b)
SC_TYPED_FIELD(alpha_mask_map_xform, float4)
SC_TYPED_FIELD(noise_map_a_xform, float4)
SC_TYPED_FIELD(noise_map_b_xform, float4)
SC_TYPED_FIELD(color_medium, float4)
SC_TYPED_FIELD(color_sharp, float4)
SC_TYPED_FIELD(color_wide, float4)
SC_TYPED_FIELD(thinness_medium, float)
SC_TYPED_FIELD(thinness_sharp, float)
SC_TYPED_FIELD(thinness_wide, float)
#elif category_self_illumination == 2
SC_TYPED_FIELD(channel_a, float4)
SC_TYPED_FIELD(channel_b, float4)
SC_TYPED_FIELD(channel_c, float4)
#elif category_self_illumination == 5
SC_MAP(self_illum_detail_map)
#elif category_self_illumination == 6
SC_MAP(meter_map)
SC_TYPED_FIELD(meter_color_off, float4)
SC_TYPED_FIELD(meter_color_on, float4)
SC_TYPED_FIELD(meter_value, float)
#elif category_self_illumination == 7
SC_TYPED_FIELD(primary_change_color_blend, float)
#endif
#endif

#if SC_DECLARE(SC_ENV) && category_environment_mapping
SC_TYPED_FIELD(env_tint_color, float3)
#if category_environment_mapping == 1
SC_CUBE(environment_map)
#elif category_environment_mapping == 2
SC_TYPED_FIELD(env_roughness_scale, float)
SC_CUBE(dynamic_environment_map_0)
SC_CUBE(dynamic_environment_map_1)
#else
SC_TEXTURE(flat_environment_map)
SC_TYPED_FIELD(flat_envmap_matrix_x, float4)
SC_TYPED_FIELD(flat_envmap_matrix_y, float4)
SC_TYPED_FIELD(flat_envmap_matrix_z, float4)
SC_TYPED_FIELD(hemisphere_percentage, float)
SC_TYPED_FIELD(env_bloom_override, float4)
SC_TYPED_FIELD(env_bloom_override_intensity, float)
#endif
#endif
#if category_environment_mapping == 3 && !SC_ENV && SC_PASS != 1 && !SC_DYNAMIC && SC_PASS != 10
SC_TYPED_FIELD(env_bloom_override_output, float3)
#endif

#if SC_DECLARE(SC_ALPHA) && category_alpha_test
SC_MAP(alpha_test_map)
#endif

#ifdef SC_PACKED_FIELDS_ONLY
#undef SC_PACKED_FIELDS_ONLY
#undef SC_TYPED_FIELD
#endif

#undef SC_DECLARE
