package main

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"

// The explicit tag name is independent of the directory that owns its HLSL.
explicit_source :: proc(short: string) -> string {
	file := strings.concatenate({short, ".hlsl"})
	if opts.cleanroom {
		for dir in ([?]string{"", "chud/", "postfx/", "shadows_cubemap/", "decorators_fx/"}) {
			name := strings.concatenate({dir, file})
			if os.exists(fmt.tprintf("%s/%s", opts.hlsl, name)) {return name}
		}
	}
	return file
}

cleanroom_compute :: proc(fx: string) -> bool {
	data, err := os.read_entire_file(fmt.tprintf("%s/%s", opts.hlsl, fx), context.temp_allocator)
	if err != nil {return false}
	for line in strings.split_lines(string(data), context.temp_allocator) {
		if strings.has_prefix(line, "//@stages ") {
			for stage in strings.fields(line[10:], context.temp_allocator) {if stage == "cs" {return true}}
		}
	}
	return false
}

cleanroom_template :: proc(ty: string, stage: Stage, ep: u8) -> string {
	if ep == 10 && ty == "custom" && stage == .PS {return "templates/particle_custom/custom_shadow.hlsl"}
	if ep == 10 && (ty == "terrain" || ty == "halogram" || ty == "custom") {return "templates/shader/shader.fx"}
	switch ty {
	case "shader": return "templates/shader/shader.fx"
	case "custom", "halogram":
		// These mesh methods use the same vertex streams and pass varyings.
		if stage == .VS {return "templates/shader/shader.fx"}
		if ty == "halogram" {return "templates/halogram/halogram.hlsl"}
		return "templates/particle_custom/custom_template.hlsl"
	case "particle": return "templates/particle_custom/particle_template.hlsl"
	case "water", "terrain": return fmt.aprintf("templates/water_terrain/%s.hlsl", ty)
	case "decal", "foliage", "cortana", "beam", "contrail", "light_volume":
		return fmt.aprintf("templates/small/%s.fx", ty)
	}
	fail("no cleanroom template for %s", ty)
}

cleanroom_mesh_vertex :: proc(j: ^Job) -> bool {
	return opts.cleanroom && j.stage == .VS && j.fx == "templates/shader/shader.fx"
}

packed_material :: proc(j: ^Job) -> bool {
	if !opts.cleanroom {return true}
	if j.uber != nil {return false}
	if j.stage != .PS {return false}
	if strings.has_prefix(j.fx, "templates/small/") {return true}
	return j.ty == "shader" && (j.ep >= 3 && j.ep <= 9 || j.ep == 11 || j.ep == 17)
}

// A glps can declare a category option that no rmt2 in this map instantiates.
// Compile the declared shadow option from the rmdf and bind it by its retail hash.
cleanroom_custom_shadows :: proc(sh: ^Map_Shaders, mc: ^Microcode_Set, jobs: ^[dynamic]Job) {
	for &ms in mc.shaders {
		if ms.stage != .PS {continue}
		for src in ms.sources {
			if src.kind != .Shared || src.name != "shaders\\custom" || src.ep != 10 || src.category < 0 {continue}
			r, ok := &sh.rmdfs[src.name]
			if !ok || len(r.vertex_types) == 0 {continue}
			if src.category >= len(r.categories) || src.option < 0 || src.option >= len(r.categories[src.category].options) {continue}
			parts := make([]string, len(r.categories), context.temp_allocator)
			for &part, i in parts {part = i == src.category ? fmt.tprintf("%d", src.option) : "0"}
			name := fmt.aprintf("%s\\shadow_generate\\_%s", src.name, strings.join(parts, "_", context.temp_allocator))
			append(jobs, Job{kind = 1, stage = .PS, ep = src.ep, vt = int(r.vertex_types[0]),
				name = name, ty = "custom", fx = cleanroom_template("custom", .PS, 10), rmdf = r,
				function_hash = ms.hash, dir = fmt.aprintf("%s/shared/custom/%016x", opts.work, ms.hash)})
			break
		}
	}
}

cleanroom_water_surface :: proc(j: ^Job) -> bool {
	return j.kind == 1 && j.stage == .VS && j.ty == "water" && vertex_names[j.vt] == "water" &&
	       (entry_names[j.ep] == "static_per_pixel" || entry_names[j.ep] == "static_per_vertex")
}

validate_water_patch_jobs :: proc(jobs: []Job) {
	Key :: struct {name: string, ep, vt: int}
	vertex: map[Key]^Job
	defer delete(vertex)
	for &j in jobs {
		if cleanroom_water_surface(&j) {vertex[Key{j.name, j.ep, j.vt}] = &j}
	}
	for &j in jobs {
		if j.kind != WATER_PATCH_KIND {continue}
		if j.status != .Ok {
			fail("%s %s: water patch %s failed: %s", j.name, entry_names[j.ep], stage_name[j.stage], j.message)
		}
		if j.stage != .DS {
			if len(j.refl.bindings) != 0 {fail("%s: water patch %s has resources", j.name, stage_name[j.stage])}
			continue
		}
		// The domain shader consumes the original vertex shader's retail gathers and sampler indices.
		vs := vertex[Key{j.name, j.ep, j.vt}]
		a, b := &vs.refl, &j.refl
		if vs.status != .Ok || a.material_size != b.material_size || !slice.equal(a.params[:], b.params[:]) ||
		   !slice.equal(a.bindings[:], b.bindings[:]) || len(a.cbuffers) != len(b.cbuffers) {
			fail("%s %s: water vertex and domain resource layouts differ", j.name, entry_names[j.ep])
		}
		for &c, i in a.cbuffers {
			if c.name != b.cbuffers[i].name || !same_cbuffer_layout(&c, &b.cbuffers[i]) {
				fail("%s %s: water vertex and domain layouts differ for %s", j.name, entry_names[j.ep], c.name)
			}
		}
	}
}
