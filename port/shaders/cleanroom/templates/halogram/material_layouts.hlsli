// Material descriptors in declaration order. Arguments are the physical Xbox slots.
// On PC these same lists construct the compact constant buffer and texture table.

#define HG_TEXTURED(slotAlbedoColor, slotBaseMapXform, slotDetailXform, slotBaseMap, slotDetailMap) \
    HG_VECTOR(albedo_color, slotAlbedoColor) \
    HG_VECTOR(base_map_xform, slotBaseMapXform) \
    HG_VECTOR(detail_map_xform, slotDetailXform) \
    HG_PC_TINT \
    HG_TEXTURE(base_map, slotBaseMap) \
    HG_TEXTURE(detail_map, slotDetailMap)

#define HG_SIMPLE(slotIntensity, slotMapXform, slotColor, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_SHADOW(slotShadowDepthMap1) \
    HG_COMPARISON(shadow_depth_map_1, slotShadowDepthMap1)

#define HG_GEL(slotGelTexture) \
    HG_TEXTURE(dynamic_light_gel_texture, slotGelTexture)

#define HG_EDGE(slotCenterTint, slotEdgeTint, slotPower) \
    HG_RGB(edge_fade_center_tint, slotCenterTint) \
    HG_RGB(edge_fade_edge_tint, slotEdgeTint) \
    HG_SCALAR(edge_fade_power, slotPower)

#define HG_ONE_OVERLAY(slotMapXform, slotTint, slotIntensity, slotMap) \
    HG_VECTOR(overlay_map_xform, slotMapXform) \
    HG_VECTOR(overlay_tint, slotTint) \
    HG_SCALAR(overlay_intensity, slotIntensity) \
    HG_TEXTURE(overlay_map, slotMap)

#define HG_CHANNELS(slotIntensity, slotMapXform, slotChannelA, slotChannelB, slotChannelC, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(channel_a, slotChannelA) \
    HG_VECTOR(channel_b, slotChannelB) \
    HG_VECTOR(channel_c, slotChannelC) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_ADDED_DETAIL(slotMapXform, slotTint, slotIntensity, slotDetailXform, slotMap, slotDetailMap) \
    HG_VECTOR(overlay_map_xform, slotMapXform) \
    HG_VECTOR(overlay_tint, slotTint) \
    HG_SCALAR(overlay_intensity, slotIntensity) \
    HG_VECTOR(overlay_detail_map_xform, slotDetailXform) \
    HG_TEXTURE(overlay_map, slotMap) \
    HG_TEXTURE(overlay_detail_map, slotDetailMap)

#define HG_PLASMA(slotIntensity, slotAlphaMaskMapXform, slotNoiseMapAXform, slotNoiseMapBXform, slotColorMedium, slotColorSharp, slotColorWide, slotThinnessMedium, slotThinnessSharp, slotThinnessWide, slotAlphaMaskMap, slotNoiseMapA, slotNoiseMapB) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(alpha_mask_map_xform, slotAlphaMaskMapXform) \
    HG_VECTOR(noise_map_a_xform, slotNoiseMapAXform) \
    HG_VECTOR(noise_map_b_xform, slotNoiseMapBXform) \
    HG_VECTOR(color_medium, slotColorMedium) \
    HG_VECTOR(color_sharp, slotColorSharp) \
    HG_VECTOR(color_wide, slotColorWide) \
    HG_SCALAR(thinness_medium, slotThinnessMedium) \
    HG_SCALAR(thinness_sharp, slotThinnessSharp) \
    HG_SCALAR(thinness_wide, slotThinnessWide) \
    HG_TEXTURE(alpha_mask_map, slotAlphaMaskMap) \
    HG_TEXTURE(noise_map_a, slotNoiseMapA) \
    HG_TEXTURE(noise_map_b, slotNoiseMapB)

#define HG_WARP(slotWarpMapXform, slotWarpAmountX, slotWarpAmountY, slotWarpMap) \
    HG_VECTOR(warp_map_xform, slotWarpMapXform) \
    HG_SCALAR(warp_amount_x, slotWarpAmountX) \
    HG_SCALAR(warp_amount_y, slotWarpAmountY) \
    HG_TEXTURE(warp_map, slotWarpMap)

#define HG_FROM_ALBEDO(slotIntensity, slotColor) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_color, slotColor)

#define HG_ILLUM_DETAIL(slotIntensity, slotMapXform, slotColor, slotDetailXform, slotMap, slotDetailMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_VECTOR(self_illum_detail_map_xform, slotDetailXform) \
    HG_TEXTURE(self_illum_map, slotMap) \
    HG_TEXTURE(self_illum_detail_map, slotDetailMap)

#define HG_CHANGE(slotPrimaryChangeColor) \
    HG_RGB(primary_change_color, slotPrimaryChangeColor)

#define HG_ILLUM_DIFFUSE(slotIntensity, slotMapXform, slotColor, slotPrimaryChangeColorBlend, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_SCALAR(primary_change_color_blend, slotPrimaryChangeColorBlend) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_VOLUME(slotIntensity, slotMapXform, slotColor, slotLayerDepth, slotLayerContrast, slotAspectRatio, slotDepthDarken, slotLayerCount, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_SCALAR(layer_depth, slotLayerDepth) \
    HG_SCALAR(layer_contrast, slotLayerContrast) \
    HG_SCALAR(texcoord_aspect_ratio, slotAspectRatio) \
    HG_SCALAR(depth_darken, slotDepthDarken) \
    HG_COUNT(slotLayerCount) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_FLAT_VOLUME(slotIntensity, slotMapXform, slotColor, slotLayerContrast, slotDepthDarken, slotLayerCount, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_SCALAR(layer_contrast, slotLayerContrast) \
    HG_SCALAR(depth_darken, slotDepthDarken) \
    HG_COUNT(slotLayerCount) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_MODULATED_DETAIL(slotMapXform, slotTint, slotIntensity, slotDetailXform, slotMultiplyMapXform, slotMap, slotDetailMap, slotMultiplyMap) \
    HG_VECTOR(overlay_map_xform, slotMapXform) \
    HG_VECTOR(overlay_tint, slotTint) \
    HG_SCALAR(overlay_intensity, slotIntensity) \
    HG_VECTOR(overlay_detail_map_xform, slotDetailXform) \
    HG_VECTOR(overlay_multiply_map_xform, slotMultiplyMapXform) \
    HG_TEXTURE(overlay_map, slotMap) \
    HG_TEXTURE(overlay_detail_map, slotDetailMap) \
    HG_TEXTURE(overlay_multiply_map, slotMultiplyMap)

#define HG_SCOPE(slotIntensity, slotMapXform, slotColor, slotHeatColor, slotMap) \
    HG_SCALAR(self_illum_intensity, slotIntensity) \
    HG_VECTOR(self_illum_map_xform, slotMapXform) \
    HG_VECTOR(self_illum_color, slotColor) \
    HG_RGB(self_illum_heat_color, slotHeatColor) \
    HG_TEXTURE(self_illum_map, slotMap)

#define HG_SOLID(slotAlbedoColor) \
    HG_VECTOR(albedo_color, slotAlbedoColor) \
    HG_PC_TINT

#define HG_DETAIL_RGBA(slotBaseMapXform, slotDetailXform, slotDetailMap2Xform, slotDetailOverlayXform, slotBaseMap, slotDetailMap, slotDetailMap2, slotDetailOverlay) \
    HG_VECTOR(base_map_xform, slotBaseMapXform) \
    HG_VECTOR(detail_map_xform, slotDetailXform) \
    HG_PC_TINT \
    HG_VECTOR(detail_map2_xform, slotDetailMap2Xform) \
    HG_VECTOR(detail_map_overlay_xform, slotDetailOverlayXform) \
    HG_TEXTURE(base_map, slotBaseMap) \
    HG_TEXTURE(detail_map, slotDetailMap) \
    HG_TEXTURE(detail_map2, slotDetailMap2) \
    HG_TEXTURE(detail_map_overlay, slotDetailOverlay)

#define HG_DETAIL_ALPHA(slotBaseMapXform, slotDetailXform, slotDetailMap2Xform, slotDetailOverlayXform, slotBaseMap, slotDetailMap, slotDetailMap2, slotDetailOverlay) \
    HG_VECTOR(base_map_xform, slotBaseMapXform) \
    HG_VECTOR(detail_map_xform, slotDetailXform) \
    HG_VECTOR(detail_map2_xform, slotDetailMap2Xform) \
    HG_VECTOR(detail_map_overlay_xform, slotDetailOverlayXform) \
    HG_TEXTURE(base_map, slotBaseMap) \
    HG_TEXTURE(detail_map, slotDetailMap) \
    HG_TEXTURE(detail_map2, slotDetailMap2) \
    HG_TEXTURE(detail_map_overlay, slotDetailOverlay)

// Distinct pass layouts shared by the 60 material tuples.

#define HG_LAYOUT_1 \
    HG_TEXTURED(c98, c99, c234, 0, 1)

#define HG_LAYOUT_2 \
    HG_SIMPLE(c98, c99, c234, 0)

#define HG_LAYOUT_3 \
    HG_SHADOW(0) \
    HG_GEL(1)

#define HG_LAYOUT_4 \
    HG_SIMPLE(c98, c99, c234, 0) \
    HG_EDGE(c235, c100, c101)

#define HG_LAYOUT_5 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_SHADOW(2) \
    HG_GEL(3)

#define HG_LAYOUT_6 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_SIMPLE(c235, c100, c101, 2)

#define HG_LAYOUT_7 \
    HG_SIMPLE(c98, c99, c234, 0) \
    HG_ONE_OVERLAY(c235, c100, c101, 1) \
    HG_EDGE(c102, c103, c104)

#define HG_LAYOUT_8 \
    HG_CHANNELS(c98, c99, c234, c235, c100, 0) \
    HG_ADDED_DETAIL(c101, c102, c103, c104, 1, 2) \
    HG_EDGE(c105, c106, c107)

#define HG_LAYOUT_9 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_CHANNELS(c235, c100, c101, c102, c103, 2)

#define HG_LAYOUT_10 \
    HG_CHANNELS(c98, c99, c234, c235, c100, 0) \
    HG_ONE_OVERLAY(c101, c102, c103, 1) \
    HG_EDGE(c104, c105, c106)

#define HG_LAYOUT_11 \
    HG_PLASMA(c98, c99, c234, c235, c100, c101, c102, c103, c104, c105, 0, 1, 2) \
    HG_EDGE(c106, c107, c236)

#define HG_LAYOUT_12 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_PLASMA(c235, c100, c101, c102, c103, c104, c105, c106, c107, c236, 2, 3, 4)

#define HG_LAYOUT_13 \
    HG_PLASMA(c98, c99, c234, c235, c100, c101, c102, c103, c104, c105, 0, 1, 2) \
    HG_ONE_OVERLAY(c106, c107, c236, 3)

#define HG_LAYOUT_14 \
    HG_PLASMA(c98, c99, c234, c235, c100, c101, c102, c103, c104, c105, 0, 1, 2) \
    HG_ADDED_DETAIL(c106, c107, c236, c237, 3, 4)

#define HG_LAYOUT_15 \
    HG_PLASMA(c98, c99, c234, c235, c100, c101, c102, c103, c104, c105, 0, 1, 2) \
    HG_ADDED_DETAIL(c106, c107, c236, c237, 3, 4) \
    HG_EDGE(c238, c239, c240)

#define HG_LAYOUT_16 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_WARP(c235, c100, c101, 2)

#define HG_LAYOUT_17 \
    HG_WARP(c98, c99, c234, 0) \
    HG_PLASMA(c235, c100, c101, c102, c103, c104, c105, c106, c107, c236, 1, 2, 3) \
    HG_ADDED_DETAIL(c237, c238, c239, c240, 4, 5)

#define HG_LAYOUT_18 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_WARP(c235, c100, c101, 2) \
    HG_SHADOW(3) \
    HG_GEL(4)

#define HG_LAYOUT_19 \
    HG_WARP(c98, c99, c234, 0) \
    HG_PLASMA(c235, c100, c101, c102, c103, c104, c105, c106, c107, c236, 1, 2, 3) \
    HG_ADDED_DETAIL(c237, c238, c239, c240, 4, 5) \
    HG_EDGE(c241, c242, c243)

#define HG_LAYOUT_20 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_FROM_ALBEDO(c235, c100) \
    HG_EDGE(c101, c102, c103)

#define HG_LAYOUT_21 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_FROM_ALBEDO(c235, c100)

#define HG_LAYOUT_22 \
    HG_ILLUM_DETAIL(c98, c99, c234, c235, 0, 1)

#define HG_LAYOUT_23 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_ILLUM_DETAIL(c235, c100, c101, c102, 2, 3)

#define HG_LAYOUT_24 \
    HG_ILLUM_DETAIL(c98, c99, c234, c235, 0, 1) \
    HG_EDGE(c100, c101, c102)

#define HG_LAYOUT_25 \
    HG_ILLUM_DETAIL(c98, c99, c234, c235, 0, 1) \
    HG_ONE_OVERLAY(c100, c101, c102, 2) \
    HG_EDGE(c103, c104, c105)

#define HG_LAYOUT_26 \
    HG_ILLUM_DETAIL(c98, c99, c234, c235, 0, 1) \
    HG_ADDED_DETAIL(c100, c101, c102, c103, 2, 3) \
    HG_EDGE(c104, c105, c106)

#define HG_LAYOUT_27 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_CHANGE(c235) \
    HG_ILLUM_DIFFUSE(c100, c101, c102, c103, 2)

#define HG_LAYOUT_28 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_CHANGE(c235) \
    HG_ILLUM_DIFFUSE(c100, c101, c102, c103, 2) \
    HG_EDGE(c104, c105, c106)

#define HG_LAYOUT_29 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_CHANGE(c235) \
    HG_ILLUM_DIFFUSE(c100, c101, c102, c103, 2) \
    HG_ONE_OVERLAY(c104, c105, c106, 3)

#define HG_LAYOUT_30 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_CHANGE(c235) \
    HG_ILLUM_DIFFUSE(c100, c101, c102, c103, 2) \
    HG_ONE_OVERLAY(c104, c105, c106, 3) \
    HG_EDGE(c107, c236, c237)

#define HG_LAYOUT_31 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_ONE_OVERLAY(c104, c105, c106, 1)

#define HG_LAYOUT_32 \
    HG_FLAT_VOLUME(c98, c99, c234, c235, c100, c101, 0)

#define HG_LAYOUT_33 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_ADDED_DETAIL(c104, c105, c106, c107, 1, 2)

#define HG_LAYOUT_34 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0)

#define HG_LAYOUT_35 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_FLAT_VOLUME(c235, c100, c101, c102, c103, c104, 2)

#define HG_LAYOUT_36 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_EDGE(c104, c105, c106)

#define HG_LAYOUT_37 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_ONE_OVERLAY(c104, c105, c106, 1) \
    HG_EDGE(c107, c236, c237)

#define HG_LAYOUT_38 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_ADDED_DETAIL(c104, c105, c106, c107, 1, 2) \
    HG_EDGE(c236, c237, c238)

#define HG_LAYOUT_39 \
    HG_VOLUME(c98, c99, c234, c235, c100, c101, c102, c103, 0) \
    HG_MODULATED_DETAIL(c104, c105, c106, c107, c236, 1, 2, 3) \
    HG_EDGE(c237, c238, c239)

#define HG_LAYOUT_40 \
    HG_WARP(c98, c99, c234, 0) \
    HG_VOLUME(c235, c100, c101, c102, c103, c104, c105, c106, 1)

#define HG_LAYOUT_41 \
    HG_WARP(c98, c99, c234, 0) \
    HG_VOLUME(c235, c100, c101, c102, c103, c104, c105, c106, 1) \
    HG_ONE_OVERLAY(c107, c236, c237, 2)

#define HG_LAYOUT_42 \
    HG_WARP(c98, c99, c234, 0) \
    HG_VOLUME(c235, c100, c101, c102, c103, c104, c105, c106, 1) \
    HG_ADDED_DETAIL(c107, c236, c237, c238, 2, 3)

#define HG_LAYOUT_43 \
    HG_WARP(c98, c99, c234, 0) \
    HG_VOLUME(c235, c100, c101, c102, c103, c104, c105, c106, 1) \
    HG_ADDED_DETAIL(c107, c236, c237, c238, 2, 3) \
    HG_EDGE(c239, c240, c241)

#define HG_LAYOUT_44 \
    HG_WARP(c98, c99, c234, 0) \
    HG_VOLUME(c235, c100, c101, c102, c103, c104, c105, c106, 1) \
    HG_MODULATED_DETAIL(c107, c236, c237, c238, c239, 2, 3, 4) \
    HG_EDGE(c240, c241, c242)

#define HG_LAYOUT_45 \
    HG_SCOPE(c98, c99, c234, c235, 0) \
    HG_ADDED_DETAIL(c100, c101, c102, c103, 1, 2)

#define HG_LAYOUT_46 \
    HG_SCOPE(c98, c99, c234, c235, 0)

#define HG_LAYOUT_47 \
    HG_TEXTURED(c98, c99, c234, 0, 1) \
    HG_SCOPE(c235, c100, c101, c102, 2)

#define HG_LAYOUT_48 \
    HG_SCOPE(c98, c99, c234, c235, 0) \
    HG_ONE_OVERLAY(c100, c101, c102, 1)

#define HG_LAYOUT_49 \
    HG_SOLID(c98)

#define HG_LAYOUT_50 \
    HG_SOLID(c98) \
    HG_SHADOW(0) \
    HG_GEL(1)

#define HG_LAYOUT_51 \
    HG_SOLID(c98) \
    HG_SIMPLE(c99, c234, c235, 0)

#define HG_LAYOUT_52 \
    HG_SOLID(c98) \
    HG_PLASMA(c99, c234, c235, c100, c101, c102, c103, c104, c105, c106, 0, 1, 2)

#define HG_LAYOUT_53 \
    HG_WARP(c98, c99, c234, 0) \
    HG_ILLUM_DETAIL(c235, c100, c101, c102, 1, 2) \
    HG_ADDED_DETAIL(c103, c104, c105, c106, 3, 4) \
    HG_EDGE(c107, c236, c237)

#define HG_LAYOUT_54 \
    HG_SOLID(c98) \
    HG_ILLUM_DETAIL(c99, c234, c235, c100, 0, 1)

#define HG_LAYOUT_55 \
    HG_WARP(c98, c99, c234, 0) \
    HG_ILLUM_DETAIL(c235, c100, c101, c102, 1, 2) \
    HG_MODULATED_DETAIL(c103, c104, c105, c106, c107, 3, 4, 5) \
    HG_EDGE(c236, c237, c238)

#define HG_LAYOUT_56 \
    HG_SOLID(c98) \
    HG_FLAT_VOLUME(c99, c234, c235, c100, c101, c102, 0)

#define HG_LAYOUT_57 \
    HG_SOLID(c98) \
    HG_SCOPE(c99, c234, c235, c100, 0)

#define HG_LAYOUT_58 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3)

#define HG_LAYOUT_59 \
    HG_DETAIL_ALPHA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_SIMPLE(c100, c101, c102, 4) \
    HG_EDGE(c103, c104, c105)

#define HG_LAYOUT_60 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_SHADOW(4) \
    HG_GEL(5)

#define HG_LAYOUT_61 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_SIMPLE(c100, c101, c102, 4)

#define HG_LAYOUT_62 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_WARP(c100, c101, c102, 4)

#define HG_LAYOUT_63 \
    HG_DETAIL_ALPHA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_WARP(c100, c101, c102, 4) \
    HG_SIMPLE(c103, c104, c105, 5) \
    HG_EDGE(c106, c107, c236)

#define HG_LAYOUT_64 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_WARP(c100, c101, c102, 4) \
    HG_SHADOW(5) \
    HG_GEL(6)

#define HG_LAYOUT_65 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_FROM_ALBEDO(c100, c101)

#define HG_LAYOUT_66 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_FROM_ALBEDO(c100, c101) \
    HG_EDGE(c102, c103, c104)

#define HG_LAYOUT_67 \
    HG_DETAIL_RGBA(c98, c99, c234, c235, 0, 1, 2, 3) \
    HG_FROM_ALBEDO(c100, c101) \
    HG_ONE_OVERLAY(c102, c103, c104, 4) \
    HG_EDGE(c105, c106, c107)

#define HG_LAYOUT_68 \
    HG_PLASMA(c98, c99, c234, c235, c100, c101, c102, c103, c104, c105, 0, 1, 2) \
    HG_ONE_OVERLAY(c106, c107, c236, 3) \
    HG_EDGE(c237, c238, c239)

#define HG_LAYOUT_69 \
    HG_WARP(c98, c99, c234, 0) \
    HG_PLASMA(c235, c100, c101, c102, c103, c104, c105, c106, c107, c236, 1, 2, 3) \
    HG_ONE_OVERLAY(c237, c238, c239, 4)

#define HG_LAYOUT_70 \
    HG_WARP(c98, c99, c234, 0) \
    HG_ILLUM_DETAIL(c235, c100, c101, c102, 1, 2) \
    HG_ONE_OVERLAY(c103, c104, c105, 3)

// The tuple fields are albedo, emission, blend, misc, warp, overlay and edge fade.
// Columns select the geometry, static lighting, vertex color, and projector layouts.

#define HG_TUPLE_0_1_0_0_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_2, HG_LAYOUT_2, HG_LAYOUT_3)
#define HG_TUPLE_0_1_0_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_4, HG_LAYOUT_2, HG_LAYOUT_3)
#define HG_TUPLE_0_1_1_0_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_2, HG_LAYOUT_6, HG_LAYOUT_5)
#define HG_TUPLE_0_1_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_4, HG_LAYOUT_6, HG_LAYOUT_5)
#define HG_TUPLE_0_1_1_0_0_3_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_7, HG_LAYOUT_6, HG_LAYOUT_5)
#define HG_TUPLE_0_1_1_3_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_2, HG_LAYOUT_6, HG_LAYOUT_5)
#define HG_TUPLE_0_2_1_0_0_2_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_8, HG_LAYOUT_9, HG_LAYOUT_5)
#define HG_TUPLE_0_2_1_0_0_3_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_10, HG_LAYOUT_9, HG_LAYOUT_5)
#define HG_TUPLE_0_3_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_11, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_3_1_0_0_1_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_13, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_3_1_0_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_14, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_3_1_0_0_2_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_15, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_3_1_0_1_2_0 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_17, HG_LAYOUT_12, HG_LAYOUT_18)
#define HG_TUPLE_0_3_1_0_1_2_1 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_19, HG_LAYOUT_12, HG_LAYOUT_18)
#define HG_TUPLE_0_3_1_1_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_11, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_4_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_20, HG_LAYOUT_21, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_22, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_24, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_0_1_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_25, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_0_2_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_26, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_0_3_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_25, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_3_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_22, HG_LAYOUT_23, HG_LAYOUT_5)
#define HG_TUPLE_0_7_1_0_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_27, HG_LAYOUT_27, HG_LAYOUT_5)
#define HG_TUPLE_0_7_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_28, HG_LAYOUT_27, HG_LAYOUT_5)
#define HG_TUPLE_0_7_1_0_0_1_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_29, HG_LAYOUT_27, HG_LAYOUT_5)
#define HG_TUPLE_0_7_1_0_0_1_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_30, HG_LAYOUT_27, HG_LAYOUT_5)
#define HG_TUPLE_0_8_0_0_0_1_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_31, HG_LAYOUT_32, HG_LAYOUT_3)
#define HG_TUPLE_0_8_0_0_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_33, HG_LAYOUT_32, HG_LAYOUT_3)
#define HG_TUPLE_0_8_1_0_0_0_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_34, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_0_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_36, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_1_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_31, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_1_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_37, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_33, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_2_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_38, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_3_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_31, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_3_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_37, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_0_4_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_39, HG_LAYOUT_35, HG_LAYOUT_5)
#define HG_TUPLE_0_8_1_0_1_0_0 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_40, HG_LAYOUT_35, HG_LAYOUT_18)
#define HG_TUPLE_0_8_1_0_1_1_0 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_41, HG_LAYOUT_35, HG_LAYOUT_18)
#define HG_TUPLE_0_8_1_0_1_2_0 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_42, HG_LAYOUT_35, HG_LAYOUT_18)
#define HG_TUPLE_0_8_1_0_1_2_1 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_43, HG_LAYOUT_35, HG_LAYOUT_18)
#define HG_TUPLE_0_8_1_0_1_4_1 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_44, HG_LAYOUT_35, HG_LAYOUT_18)
#define HG_TUPLE_0_9_0_0_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_45, HG_LAYOUT_46, HG_LAYOUT_3)
#define HG_TUPLE_0_9_0_2_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_45, HG_LAYOUT_47, HG_LAYOUT_5)
#define HG_TUPLE_0_9_1_0_0_1_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_48, HG_LAYOUT_47, HG_LAYOUT_5)
#define HG_TUPLE_0_9_1_0_0_2_0 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_45, HG_LAYOUT_47, HG_LAYOUT_5)
#define HG_TUPLE_2_1_1_0_0_0_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_4, HG_LAYOUT_51, HG_LAYOUT_50)
#define HG_TUPLE_2_3_1_0_0_0_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_11, HG_LAYOUT_52, HG_LAYOUT_50)
#define HG_TUPLE_2_3_1_0_0_3_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_13, HG_LAYOUT_52, HG_LAYOUT_50)
#define HG_TUPLE_2_3_1_1_0_0_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_11, HG_LAYOUT_52, HG_LAYOUT_50)
#define HG_TUPLE_2_5_1_0_1_2_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_53, HG_LAYOUT_54, HG_LAYOUT_50)
#define HG_TUPLE_2_5_1_0_1_4_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_55, HG_LAYOUT_54, HG_LAYOUT_50)
#define HG_TUPLE_2_8_0_0_0_1_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_31, HG_LAYOUT_32, HG_LAYOUT_3)
#define HG_TUPLE_2_8_1_0_1_4_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_44, HG_LAYOUT_56, HG_LAYOUT_50)
#define HG_TUPLE_2_9_1_0_0_2_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_45, HG_LAYOUT_57, HG_LAYOUT_50)
#define HG_TUPLE_6_1_3_0_0_0_1 HG_SELECT(HG_LAYOUT_58, HG_LAYOUT_59, HG_LAYOUT_61, HG_LAYOUT_60)
#define HG_TUPLE_6_1_3_0_1_0_1 HG_SELECT(HG_LAYOUT_62, HG_LAYOUT_63, HG_LAYOUT_61, HG_LAYOUT_64)
#define HG_TUPLE_6_4_1_0_0_0_0 HG_SELECT(HG_LAYOUT_58, HG_LAYOUT_65, HG_LAYOUT_65, HG_LAYOUT_60)
#define HG_TUPLE_6_4_1_0_0_0_1 HG_SELECT(HG_LAYOUT_58, HG_LAYOUT_66, HG_LAYOUT_65, HG_LAYOUT_60)
#define HG_TUPLE_6_4_1_0_0_3_1 HG_SELECT(HG_LAYOUT_58, HG_LAYOUT_67, HG_LAYOUT_65, HG_LAYOUT_60)

#define HG_TUPLE_0_3_1_0_0_3_1 HG_SELECT(HG_LAYOUT_1, HG_LAYOUT_68, HG_LAYOUT_12, HG_LAYOUT_5)
#define HG_TUPLE_0_5_1_0_1_2_1 HG_SELECT(HG_LAYOUT_16, HG_LAYOUT_53, HG_LAYOUT_23, HG_LAYOUT_18)
#define HG_TUPLE_2_1_1_0_0_0_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_2, HG_LAYOUT_51, HG_LAYOUT_50)
#define HG_TUPLE_2_3_1_0_0_1_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_13, HG_LAYOUT_52, HG_LAYOUT_50)
#define HG_TUPLE_2_3_1_0_1_3_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_69, HG_LAYOUT_52, HG_LAYOUT_50)
#define HG_TUPLE_2_5_1_0_0_0_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_24, HG_LAYOUT_54, HG_LAYOUT_50)
#define HG_TUPLE_2_5_1_0_0_1_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_25, HG_LAYOUT_54, HG_LAYOUT_50)
#define HG_TUPLE_2_5_1_0_1_3_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_70, HG_LAYOUT_54, HG_LAYOUT_50)
#define HG_TUPLE_2_8_1_0_0_0_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_36, HG_LAYOUT_56, HG_LAYOUT_50)
#define HG_TUPLE_2_8_1_0_0_1_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_31, HG_LAYOUT_56, HG_LAYOUT_50)
#define HG_TUPLE_2_8_1_0_0_2_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_33, HG_LAYOUT_56, HG_LAYOUT_50)
#define HG_TUPLE_2_8_1_0_0_3_1 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_37, HG_LAYOUT_56, HG_LAYOUT_50)
#define HG_TUPLE_2_8_1_0_1_0_0 HG_SELECT(HG_LAYOUT_49, HG_LAYOUT_40, HG_LAYOUT_56, HG_LAYOUT_50)

#define HG_TUPLE_IMPL(a, i, b, m, w, o, e) HG_TUPLE_##a##_##i##_##b##_##m##_##w##_##o##_##e
#define HG_TUPLE(a, i, b, m, w, o, e) HG_TUPLE_IMPL(a, i, b, m, w, o, e)
#define HG_MATERIAL HG_TUPLE(category_albedo, category_self_illumination, category_blend_mode, category_misc, category_warp, category_overlay, category_edge_fade)
