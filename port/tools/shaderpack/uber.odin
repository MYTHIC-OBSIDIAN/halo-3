package main

import "core:fmt"
import "core:slice"
import "core:strings"

// Cleanroom HLSL template ubershaders (--cleanroom --uber).
// Collapses combinatorial pixel-shader template permutations into a small set of
// mobile-safe (<= 16 pixel samplers) ubershaders controlled by a uint4 MP_uber_opts
// constant word injected per retail microcode via Gather_Source.Const.

Uber_Spec :: struct {
	key:       string,            // deduplication & cache key
	fx:        string,            // HLSL path relative to opts.hlsl
	defines:   []string,          // DXC -D flags for this bucket
	opt_words: [4]u16,            // packed into uint4 MP_uber_opts
	slot_map:  map[string]string, // aliased slot base name (u2d_*, ucube_*, u3d_*) -> retail sampler name
	param_map: map[string]string, // optional MaterialParameters alias -> retail constant name
}

uber_is_aliased_slot :: proc(base: string) -> bool {
	return strings.has_prefix(base, "u2d_") ||
	       strings.has_prefix(base, "ucube_") ||
	       strings.has_prefix(base, "u3d_")
}

uber_spec :: proc(j: ^Job) -> ^Uber_Spec {
	if !opts.cleanroom || !opts.uber || j.kind != 1 || j.stage != .PS || j.function_hash != 0 {
		return nil
	}
	opts_slice := template_options(j.name)
	if len(opts_slice) == 0 {return nil}
	switch j.ty {
	case "particle": return uber_particle(j, opts_slice)
	case "decal":    return uber_decal(j, opts_slice)
	case "terrain":  return uber_terrain(j, opts_slice)
	case "halogram": return uber_halogram(j, opts_slice)
	case "shader":   return uber_shader(j, opts_slice)
	}
	return nil
}

// ---- particle (80 -> 3..4 modules) ----
// Categories:
//   [0] albedo (0..5)
//   [1] blend_mode (0..10)
//   [2] specialized_rendering (0=none, 1=distortion, 2=distortion_expensive)
//   [3] lighting (0=none, 1=per_pixel_ravi_order_3, 2=per_vertex_ravi_order_0)
//   [4] render_targets (0=ldr_and_hdr, 1=ldr_only)
//   [5] depth_fade (0..1)
//   [6] black_point (0..1)
//   [7] fog (0..1, VS only)
//   [8] frame_blend (0..1)
//   [9] self_illumination (0..1, VS only)
uber_particle :: proc(j: ^Job, o: []int) -> ^Uber_Spec {
	if j.ep != 0 || len(o) < 10 {return nil}
	albedo, blend, spec_r, lighting, rt, depth_fade, black_pt, frame_blend :=
		o[0], o[1], o[2], o[3], o[4], o[5], o[6], o[8]
	distort := spec_r != 0
	one_rt := rt != 0
	key: string
	defs: []string
	if distort {
		if one_rt {
			key = "particle_distort_1rt"
			defs = slice.clone([]string{"-DUBER_PARTICLE_DISTORT=1", "-DUBER_RENDER_TARGETS=1"})
		} else {
			key = "particle_distort_2rt"
			defs = slice.clone([]string{"-DUBER_PARTICLE_DISTORT=1", "-DUBER_RENDER_TARGETS=0"})
		}
	} else if one_rt {
		key = "particle_std_1rt"
		defs = slice.clone([]string{"-DUBER_PARTICLE_DISTORT=0", "-DUBER_RENDER_TARGETS=1"})
	} else {
		key = "particle_std_2rt"
		defs = slice.clone([]string{"-DUBER_PARTICLE_DISTORT=0", "-DUBER_RENDER_TARGETS=0"})
	}
	u := new(Uber_Spec)
	u.key = key
	u.fx = "templates/uber/particle_uber.hlsl"
	u.defines = defs
	// opt_words[0]: [0..3]=albedo, [4..7]=blend_mode, [8..9]=specialized_rendering, [10..11]=lighting
	// opt_words[1]: bit0=soft_particle, bit1=black_point, bit2=frame_blend
	soft := (depth_fade != 0 && blend != 0) ? 1 : 0
	u.opt_words[0] = u16((albedo & 0xf) | ((blend & 0xf) << 4) | ((spec_r & 0x3) << 8) | ((lighting & 0x3) << 10))
	u.opt_words[1] = u16(soft | ((black_pt != 0 ? 1 : 0) << 1) | ((frame_blend != 0 ? 1 : 0) << 2))
	return u
}

// ---- decal (50 -> 2 modules) ----
// Categories:
//   [0] albedo (0..9)
//   [1] blend_mode (0..10)
//   [2] render_pass (0=pre_lighting, 1=post_lighting)
//   [3] specular (0=leave, 1=modulate)
//   [4] bump_mapping (0=leave, 1=standard, 2=standard_mask)
//   [5] tinting (0=none, 1=unmodulated, 2=partially_modulated, 3=fully_modulated)
uber_decal :: proc(j: ^Job, o: []int) -> ^Uber_Spec {
	if j.ep != 0 || len(o) < 6 {return nil}
	albedo, blend, rpass, spec, bump, tint := o[0], o[1], o[2], o[3], o[4], o[5]
	two_rt := bump != 0 || rpass != 0
	u := new(Uber_Spec)
	u.fx = "templates/uber/decal_uber.hlsl"
	if two_rt {
		u.key = "decal_2rt"
		u.defines = slice.clone([]string{"-DUBER_DECAL_2RT=1"})
	} else {
		u.key = "decal_1rt"
		u.defines = slice.clone([]string{"-DUBER_DECAL_2RT=0"})
	}
	// opt_words[0]: [0..3]=albedo, [4..7]=blend_mode, [8]=render_pass, [9]=specular, [10..11]=bump_mapping, [12..13]=tinting
	u.opt_words[0] = u16(
		(albedo & 0xf) |
		((blend & 0xf) << 4) |
		((rpass != 0 ? 1 : 0) << 8) |
		((spec != 0 ? 1 : 0) << 9) |
		((bump & 0x3) << 10) |
		((tint & 0x3) << 12),
	)
	u.slot_map = make(map[string]string)
	if albedo == 5 {
		u.slot_map["u2d_0"] = "change_color_map"
	} else if albedo != 4 {
		u.slot_map["u2d_0"] = "base_map"
	}
	if albedo == 8 {
		u.slot_map["u2d_1"] = "vector_map"
	} else if albedo == 2 || albedo == 3 || albedo == 6 {
		u.slot_map["u2d_1"] = "alpha_map"
	}
	if albedo == 1 || albedo == 2 {
		u.slot_map["u2d_2"] = "palette"
	}
	if two_rt && bump != 0 && rpass == 0 {
		u.slot_map["u2d_bump"] = "bump_map"
	}
	return u
}

uber_work_dir :: proc(key: string) -> string {
	return fmt.aprintf("%s/uber/%s", opts.work, key)
}

// ---- terrain (230 -> 7 modules) ----
// Categories:
//   [0] blending (0=morph, 1=dynamic_morph)
//   [1] environment_map (0=none, 1=per_pixel, 2=dynamic)
//   [2] material_0 (0=diffuse, 1=glossy, 2=off)
//   [3] material_1 (0=diffuse, 1=glossy, 2=off)
//   [4] material_2 (0=diffuse, 1=glossy, 2=off)
//   [5] material_3 (0=off, 1=diffuse, 2=glossy -> normalized: 0->2, 1->0, 2->1)
uber_terrain :: proc(j: ^Job, o: []int) -> ^Uber_Spec {
	if len(o) < 6 {return nil}
	// ep 10 (shadow_generate) and ep 13 (lightmap_debug_mode) already compile to 1 module.
	switch j.ep {
	case 1, 3, 4, 5, 6, 7, 8, 9, 17:
	case: return nil
	}
	morph := o[0] != 0 ? 1 : 0
	env := o[1]
	m := [4]int{o[2], o[3], o[4], o[5] == 0 ? 2 : o[5] - 1}
	active: [4]int
	count := 0
	glossy := 0
	for i in 0 ..< 4 {
		if m[i] != 2 {
			active[count] = i
			count += 1
		}
		if m[i] == 1 {glossy = 1}
	}
	if count == 0 {return nil}
	u := new(Uber_Spec)
	u.fx = "templates/uber/terrain_uber.hlsl"
	ep_key := (j.ep >= 6 && j.ep <= 8) ? "static_prt" : entry_names[j.ep]
	u.key = fmt.aprintf("terrain_%s", ep_key)
	u.opt_words[0] = u16(
		(morph & 1) |
		((env & 3) << 1) |
		((m[0] & 3) << 3) |
		((m[1] & 3) << 5) |
		((m[2] & 3) << 7) |
		((m[3] & 3) << 9) |
		((count & 7) << 11) |
		((glossy & 1) << 14),
	)
	u.slot_map = make(map[string]string)
	if j.ep == 1 {
		u.opt_words[1] = u16(
			(active[0] & 3) |
			((active[1] & 3) << 2) |
			((active[2] & 3) << 4) |
			((active[3] & 3) << 6),
		)
		if !(count == 1 && morph == 0) {
			u.slot_map["u2d_blend"] = "blend_map"
		}
		u.param_map = make(map[string]string)
		for k in 0 ..< min(count, 3) {
			li := active[k]
			u.slot_map[fmt.aprintf("u2d_base_%d", k)] = fmt.aprintf("base_map_m_%d", li)
			u.slot_map[fmt.aprintf("u2d_detail_%d", k)] = fmt.aprintf("detail_map_m_%d", li)
			u.slot_map[fmt.aprintf("u2d_bump_%d", k)] = fmt.aprintf("bump_map_m_%d", li)
			u.param_map[fmt.aprintf("base_xform_%d", k)] = fmt.aprintf("base_map_m_%d_xform", li)
			u.param_map[fmt.aprintf("detail_xform_%d", k)] = fmt.aprintf("detail_map_m_%d_xform", li)
			u.param_map[fmt.aprintf("bump_xform_%d", k)] = fmt.aprintf("bump_map_m_%d_xform", li)
			if count < 4 {
				slot_name := k < 2 ? fmt.aprintf("u2d_extra_%d", k) : "u2d_bump_3"
				xform_name := k < 2 ? fmt.aprintf("extra_xform_%d", k) : "bump_xform_3"
				u.slot_map[slot_name] = fmt.aprintf("detail_bump_m_%d", li)
				u.param_map[xform_name] = fmt.aprintf("detail_bump_m_%d_xform", li)
			}
		}
		if count == 4 {
			u.slot_map["u2d_extra_0"] = "base_map_m_3"
			u.slot_map["u2d_extra_1"] = "detail_map_m_3"
			u.slot_map["u2d_bump_3"] = "bump_map_m_3"
			u.param_map["extra_xform_0"] = "base_map_m_3_xform"
			u.param_map["extra_xform_1"] = "detail_map_m_3_xform"
			u.param_map["bump_xform_3"] = "bump_map_m_3_xform"
		}
	} else {
		if glossy != 0 && !(count == 1 && morph == 0) {
			u.slot_map["u2d_blend"] = "blend_map"
		}
		if j.ep != 9 && j.ep != 17 && glossy != 0 {
			if env == 1 {
				u.slot_map["ucube_env0"] = "environment_map"
			} else if env == 2 {
				u.slot_map["ucube_env0"] = "dynamic_environment_map_0"
				u.slot_map["ucube_env1"] = "dynamic_environment_map_1"
			}
		}
	}
	return u
}

// ---- halogram (272 -> 8 modules) ----
// Categories:
//   [0] albedo (0, 2, 6)
//   [1] self_illumination (0..9)
//   [2] blend_mode (0..4)
//   [3] misc (0..3)
//   [4] warp (0..2)
//   [5] overlay (0..4)
//   [6] edge_fade (0..1)
uber_halogram :: proc(j: ^Job, o: []int) -> ^Uber_Spec {
	if len(o) < 7 {return nil}
	switch j.ep {
	case 1, 3, 4, 5, 6, 7, 8, 9, 14, 17:
	case: return nil
	}
	albedo, si, blend, misc, warp, overlay, edge_fade := o[0], o[1], o[2], o[3], o[4], o[5], o[6]
	is_static := j.ep >= 3 && j.ep <= 8
	is_dynamic := j.ep == 9 || j.ep == 17
	forward := blend != 0 || misc == 1 || misc == 2
	local_surface := j.ep == 1 || (forward && (!is_static || si == 4 || si == 7 || blend == 3))
	do_warp := warp != 0 && j.ep != 14 && (is_static || (local_surface && albedo != 2))
	do_debug_tint := !(is_static && si != 4 && si != 7)

	u := new(Uber_Spec)
	u.fx = "templates/uber/halogram_uber.hlsl"
	ep_key := (j.ep >= 6 && j.ep <= 8) ? "static_prt" : entry_names[j.ep]
	u.key = fmt.aprintf("halogram_%s", ep_key)
	u.opt_words[0] = u16(
		(albedo & 0xf) |
		((si & 0xf) << 4) |
		((blend & 0x7) << 8) |
		((misc & 0x3) << 11) |
		((warp & 0x3) << 13),
	)
	u.opt_words[1] = u16(
		(overlay & 0x7) |
		((edge_fade != 0 ? 1 : 0) << 3) |
		((forward ? 1 : 0) << 4) |
		((local_surface ? 1 : 0) << 5) |
		((do_warp ? 1 : 0) << 6) |
		((do_debug_tint ? 1 : 0) << 7),
	)
	u.slot_map = make(map[string]string)
	if local_surface && albedo != 2 {
		u.slot_map["u2d_0"] = "base_map"
		u.slot_map["u2d_1"] = "detail_map"
		if albedo == 6 {
			u.slot_map["u2d_2"] = "detail_map2"
			u.slot_map["u2d_3"] = "detail_map_overlay"
		}
	}
	if do_warp {
		u.slot_map["u2d_4"] = "warp_map"
	}
	if !is_dynamic && j.ep != 1 {
		switch si {
		case 1, 2, 7, 8, 9:
			u.slot_map["u2d_5"] = "self_illum_map"
		case 3:
			u.slot_map["u2d_5"] = "alpha_mask_map"
			u.slot_map["u2d_6"] = "noise_map_a"
			u.slot_map["u2d_7"] = "noise_map_b"
		case 5:
			u.slot_map["u2d_5"] = "self_illum_map"
			u.slot_map["u2d_6"] = "self_illum_detail_map"
		}
	}
	if is_static {
		switch overlay {
		case 1, 3:
			u.slot_map["u2d_8"] = "overlay_map"
		case 2:
			u.slot_map["u2d_8"] = "overlay_map"
			u.slot_map["u2d_9"] = "overlay_detail_map"
		case 4:
			u.slot_map["u2d_8"] = "overlay_map"
			u.slot_map["u2d_9"] = "overlay_detail_map"
			u.slot_map["u2d_10"] = "overlay_multiply_map"
		}
	}
	return u
}

// Assign an aliased texture slot, rejecting collisions so any unseen permutation safely falls back to specialized.
uber_bind :: proc(m: ^map[string]string, slot, retail: string) -> bool {
	if existing, ok := m[slot]; ok && existing != retail {return false}
	m[slot] = retail
	return true
}

// ---- shader (2,197 -> ~38 modules) ----
// Categories:
//   [0] albedo (0..9)
//   [1] bump_mapping (0..2)
//   [2] alpha_test (0..1)
//   [3] specular_mask (0..2)
//   [4] material_model (0..7)
//   [5] environment_mapping (0..3)
//   [6] self_illumination (0..8)
//   [7] blend_mode (0..5)
//   [8] parallax (0..3)
//   [9] misc (0..3)
uber_shader :: proc(j: ^Job, o: []int) -> ^Uber_Spec {
	if len(o) < 10 {return nil}
	// Leave shadow_generate (ep 10, 3 mods, depth-only fast path) and active_camo (ep 12, 4 mods) specialized.
	switch j.ep {
	case 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 14, 17:
	case: return nil
	}
	albedo, bump, alpha_test, spec_mask, mm, env, si, blend, parallax, misc :=
		o[0], o[1], o[2], o[3], o[4], o[5], o[6], o[7], o[8], o[9]

	is_gbuffer := j.ep == 1 || j.ep == 2
	is_static := j.ep >= 3 && j.ep <= 8
	is_dynamic := j.ep == 9 || j.ep == 17
	is_vc := j.ep == 14
	is_multiply := blend == 2 || blend == 4
	forward := blend != 0 || misc == 1 || misc == 2
	rotating := misc == 3
	use_atoc := (mm == 3 || mm == 4) && blend == 0
	sc_alpha := j.ep != 13 && (blend == 0 || !(mm == 0 || mm == 3 || mm == 4))
	do_alpha_test := alpha_test != 0 && sc_alpha

	bucket := -1
	bname := ""
	switch {
	case is_gbuffer:
		bucket, bname = 0, "gbuffer"
	case j.ep == 13:
		bucket, bname = 1, "debug"
	case is_vc:
		if forward {bucket, bname = 3, "vc_fwd"} else {bucket, bname = 2, "vc_def"}
	case is_static:
		if forward {
			if mm == 6 {return nil} // no forward organism shaders in retail; fallback safely
			if mm == 1 {bucket, bname = 7, "fwd_ct"} else {bucket, bname = 8, "fwd_std"}
		} else {
			if mm == 1 {bucket, bname = 4, "def_ct"} else if mm == 6 {bucket, bname = 6, "def_org"} else {bucket, bname = 5, "def_std"}
		}
	case is_dynamic:
		if forward {
			if mm == 6 {return nil}
			bucket, bname = 11, "dyn_fwd"
		} else {
			if mm == 6 {bucket, bname = 10, "dyn_org"} else {bucket, bname = 9, "dyn_def"}
		}
	}
	if bucket < 0 {return nil}

	slots := make(map[string]string)
	ok := true

	// Bind albedo textures
	has_albedo := bucket == 0 || bucket == 3 || bucket == 7 || bucket == 8 || bucket == 11
	if has_albedo && albedo != 2 {
		ok = ok && uber_bind(&slots, "u2d_0", "base_map")
		ok = ok && uber_bind(&slots, "u2d_1", "detail_map")
		switch albedo {
		case 1, 5, 6, 7, 9: ok = ok && uber_bind(&slots, "u2d_2", "detail_map2")
		case 3, 4:          ok = ok && uber_bind(&slots, "u2d_2", "change_color_map")
		case 8:             ok = ok && uber_bind(&slots, "u2d_2", "color_mask_map")
		}
		if albedo == 5 || albedo == 6 {
			if bucket == 7 {ok = false} // fwd_ct has no u2d_3
			else {ok = ok && uber_bind(&slots, "u2d_3", albedo == 5 ? "detail_map3" : "detail_map_overlay")}
		}
	}

	// Bind bump textures
	has_bump := bucket == 0 || bucket == 1 || bucket == 7 || bucket == 8 || bucket == 11
	if has_bump && bump != 0 {
		ok = ok && uber_bind(&slots, "u2d_bump_0", "bump_map")
		if bump == 2 {ok = ok && uber_bind(&slots, "u2d_bump_1", "bump_detail_map")}
	}

	// Bind parallax textures
	has_parallax := bucket == 0 || bucket >= 4
	if has_parallax && parallax != 0 {
		ok = ok && uber_bind(&slots, "u2d_4", "height_map")
		if parallax == 3 {
			if bucket == 7 {ok = false}
			else if bucket == 8 {ok = ok && uber_bind(&slots, "u2d_smask", "height_scale_map")}
			else {ok = ok && uber_bind(&slots, "u2d_5", "height_scale_map")}
		}
	}

	// Bind alpha test texture
	if do_alpha_test && bucket != 1 {
		alpha_slot := "u2d_6"
		if bucket == 7 {alpha_slot = "u2d_bump_1"}
		else if bucket == 8 {alpha_slot = "u2d_2"}
		ok = ok && uber_bind(&slots, alpha_slot, "alpha_test_map")
	}

	// Bind specular mask & Cook-Torrance material_texture
	if (bucket == 4 || bucket == 5 || bucket == 7 || bucket == 8 || bucket == 9 || bucket == 11) && (spec_mask == 2 || spec_mask == 3) {
		ok = ok && uber_bind(&slots, "u2d_smask", "specular_mask_texture")
	}
	if (bucket == 4 || bucket == 7 || bucket == 9 || bucket == 11) && mm == 1 {
		ok = ok && uber_bind(&slots, "u2d_mat", "material_texture")
	}

	// Bind self-illumination textures
	if bucket >= 2 && bucket <= 8 && si != 0 {
		si0 := bucket == 7 ? "u2d_4" : "u2d_si0"
		si1 := bucket == 7 ? "u2d_2" : "u2d_si1"
		si2 := bucket == 7 ? "u2d_bump_1" : (bucket == 8 ? "u2d_3" : "u2d_si2")
		switch si {
		case 1, 2, 7, 8:
			ok = ok && uber_bind(&slots, si0, "self_illum_map")
		case 5:
			ok = ok && uber_bind(&slots, si0, "self_illum_map")
			ok = ok && uber_bind(&slots, si1, "self_illum_detail_map")
		case 6:
			ok = ok && uber_bind(&slots, si0, "meter_map")
		case 3:
			ok = ok && uber_bind(&slots, si0, "alpha_mask_map")
			ok = ok && uber_bind(&slots, si1, "noise_map_a")
			ok = ok && uber_bind(&slots, si2, "noise_map_b")
		}
	}

	// Bind environment map textures
	if bucket >= 4 && bucket <= 8 && !is_multiply {
		switch env {
		case 1:
			ok = ok && uber_bind(&slots, "ucube_env0", "environment_map")
		case 2:
			ok = ok && uber_bind(&slots, "ucube_env0", "dynamic_environment_map_0")
			ok = ok && uber_bind(&slots, "ucube_env1", "dynamic_environment_map_1")
		case 3:
			fenv_slot := "u2d_fenv"
			if bucket == 4 || bucket == 6 {fenv_slot = "u2d_5"}
			else if bucket == 7 {fenv_slot = "u2d_bump_1"}
			ok = ok && uber_bind(&slots, fenv_slot, "flat_environment_map")
		}
	}

	if !ok {
		delete(slots)
		return nil
	}

	u := new(Uber_Spec)
	u.fx = "templates/uber/shader_uber.hlsl"
	ep_key := (j.ep >= 6 && j.ep <= 8) ? "static_prt" : entry_names[j.ep]
	at_flag := (bucket != 1 && do_alpha_test) ? 1 : 0
	u.key = fmt.aprintf("shader_%s_%s_at%d", ep_key, bname, at_flag)
	u.defines = slice.clone([]string{
		fmt.aprintf("-DUBER_BUCKET=%d", bucket),
		fmt.aprintf("-DUBER_ALPHA_TEST=%d", at_flag),
	})
	u.opt_words[0] = u16(
		(albedo & 0xf) |
		((bump & 0x3) << 4) |
		((do_alpha_test ? 1 : 0) << 6) |
		((spec_mask & 0x3) << 7) |
		((mm & 0x7) << 9) |
		((env & 0x3) << 12) |
		((rotating ? 1 : 0) << 14) |
		((use_atoc ? 1 : 0) << 15),
	)
	u.opt_words[1] = u16(
		(si & 0xf) |
		((blend & 0x7) << 4) |
		((parallax & 0x3) << 7) |
		((is_multiply ? 1 : 0) << 9),
	)
	u.slot_map = slots
	return u
}
