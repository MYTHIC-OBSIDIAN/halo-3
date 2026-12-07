// Define SC_PORT_RETAIL for the port profile with Xenos detail normals and 16 PC light slots.
// The category_* integers are the ten fields of a shader template tag.
// The entry_point token selects both the interpolator layout and the live material parameters.
#ifndef SC_OPTIONS_HLSLI
#define SC_OPTIONS_HLSLI

#define SC_JOIN_I(a,b) a##b
#define SC_JOIN(a,b) SC_JOIN_I(a,b)
#define SC_PASS_albedo 1
#define SC_PASS_static_default 2
#define SC_PASS_static_per_pixel 3
#define SC_PASS_static_per_vertex 4
#define SC_PASS_static_sh 5
#define SC_PASS_static_prt_ambient 6
#define SC_PASS_static_prt_linear 7
#define SC_PASS_static_prt_quadratic 8
#define SC_PASS_dynamic_light 9
#define SC_PASS_shadow_generate 10
#define SC_PASS_active_camo 12
#define SC_PASS_lightmap_debug_mode 13
#define SC_PASS_static_per_vertex_color 14
#define SC_PASS_dynamic_light_cinematic 17
#ifndef entry_point
#define entry_point albedo
#endif
#define SC_PASS SC_JOIN(SC_PASS_,entry_point)

#ifndef bitmap_rotation
#define bitmap_rotation (category_misc == 3)
#endif

#define SC_GBUFFER (SC_PASS == 1 || SC_PASS == 2)
#define SC_STATIC (SC_PASS >= 3 && SC_PASS <= 8)
#define SC_DYNAMIC (SC_PASS == 9 || SC_PASS == 17)
#define SC_VERTEX_COLOR (SC_PASS == 14)
#define SC_MULTIPLY (category_blend_mode == 2 || category_blend_mode == 4)
#if defined(maybe_calc_albedo) || category_blend_mode || category_misc == 1 || category_misc == 2
#define SC_FORWARD 1
#else
#define SC_FORWARD 0
#endif

#define SC_ALBEDO (SC_GBUFFER || (SC_FORWARD && (SC_STATIC || SC_DYNAMIC || SC_VERTEX_COLOR)))
#define SC_NORMAL (SC_GBUFFER || SC_PASS == 13 || (SC_FORWARD && (SC_STATIC || SC_DYNAMIC)))
#define SC_PARALLAX (SC_GBUFFER || SC_STATIC || SC_DYNAMIC)
#define SC_EMISSIVE (SC_STATIC || SC_VERTEX_COLOR)
#define SC_ENV (SC_STATIC && !SC_MULTIPLY)
#if defined(pc)
// The PC diffuse-only path preserves pigment alpha in both G-buffer targets.
#define SC_ATOC (category_material_model == 3 || category_material_model == 4)
#define SC_CLIP_ALPHA 1
#else
#define SC_ATOC (category_material_model == 0 || category_material_model == 3 || category_material_model == 4)
#ifdef NO_ALPHA_TO_COVERAGE
#define SC_CLIP_ALPHA 1
#else
#define SC_CLIP_ALPHA (SC_PASS == 10 || !SC_ATOC)
#endif
#endif
#ifdef SC_PORT_RETAIL
#define SC_ALPHA (SC_PASS != 12 && SC_PASS != 13 && (SC_PASS == 10 || category_blend_mode == 0 || !(category_material_model == 0 || category_material_model == 3 || category_material_model == 4)))
#else
#define SC_ALPHA (SC_PASS != 12 && SC_PASS != 13 && (SC_CLIP_ALPHA || category_blend_mode == 0))
#endif
#endif
