package main

import "core:mem"
import "core:slice"
import spv "../xenos_spirv"

// DXC numbers sampled images from 100. CleanroomFetch contains one float4 per image.
// Its magnitude scales the result by the fetch exponent. Negative components request PWL decoding.
FETCH_BINDING :: 48
FETCH_SLOTS :: 32

// The four Xenos gamma segments have increasing slopes. Their maximum
// selects the active line at codes 64, 96 and 192, independently per channel.
fetch_gamma_to_linear :: proc(b: ^spv.Builder, color: u32) -> u32 {
	v := b.t_vec[4]
	k :: proc(b: ^spv.Builder, x: f32) -> u32 {return spv.const_splat(b, 4, x)}
	// Preserve the retail rounding boundaries when the driver inlines the fetch.
	g := spv.ext(b, v, .NClamp, color, k(b, 0), k(b, 1))
	x := spv.arith(b, .VectorTimesScalar, v, g, spv.const_f32(b, 255))
	line :: proc(b: ^spv.Builder, x: u32, slope, offset: f32) -> u32 {
		scaled := spv.arith(b, .VectorTimesScalar, b.t_vec[4], x, spv.const_f32(b, slope))
		return spv.arith(b, .FAdd, b.t_vec[4], scaled, k(b, offset))
	}
	low := spv.ext(b, v, .FMax, x, line(b, x, 2, -64))
	high := spv.ext(b, v, .FMax, line(b, x, 4, -256), line(b, x, 8, -1024))
	value := spv.ext(b, v, .FMax, low, high)
	// The truncation correction is zero throughout the first two segments
	// (value < 128), so they can use the third segment's scale.
	last := spv.op1(b, .FOrdGreaterThanEqual, b.t_bvec[4], g, k(b, 192.0/255.0))
	scale := spv.select(b, v, last, k(b, 8.0/1024.0), k(b, 4.0/1024.0))
	// Both scale factors are exact binary16 constants. Keep the code value,
	// product and truncation FP32 through the integer correction boundary.
	relaxed_precision :: spv.Decoration(0)
	spv.decorate(b, scale, relaxed_precision)
	correction := spv.ext(b, v, .Trunc, spv.arith(b, .FMul, v, value, scale))
	return spv.arith(b, .VectorTimesScalar, v, spv.arith(b, .FAdd, v, value, correction), spv.const_f32(b, 1.0/1023.0))
}

fetch_function :: proc(b: ^spv.Builder, buffer: u32, stage: Stage) -> u32 {
	vector := b.t_vec[4]
	fn := spv.id(b)
	spv.op0(b, .Function, vector, fn, 0, spv.type_get(b, .TypeFunction, vector, vector, b.t_uint))
	color := spv.op1(b, .FunctionParameter, vector)
	slot := spv.op1(b, .FunctionParameter, b.t_uint)
	spv.op0(b, .Label, spv.id(b))
	ptr := spv.op1(b, .AccessChain, spv.type_ptr(b, .Uniform, vector), buffer, spv.const_u32(b, 0), slot)
	scale := spv.load(b, vector, ptr)
	gamma := spv.op1(b, .FOrdLessThan, b.t_bvec[4], scale, spv.const_splat(b, 4, 0))
	decoded := stage == .PS ? fetch_gamma_to_linear(b, color) : spv.pwl_gamma_to_linear(b, color)
	linear := spv.select(b, vector, gamma, decoded, color)
	result := spv.op1(b, .FMul, vector, linear, spv.ext(b, vector, .FAbs, scale))
	spv.op0(b, .ReturnValue, result)
	spv.op0(b, .FunctionEnd)
	return fn
}

// Insert the device's conversion immediately after ordinary sampled float4 reads.
// Depth comparisons return a test result. Storage reads and image queries have no sampler conversion.
cleanroom_fetch_module :: proc(code: []u8, stage: Stage) -> []u8 {
	if stage == .CS {return code}
	result_allocator := context.allocator
	context.allocator = context.temp_allocator
	words := ([^]u32)(raw_data(code))[:len(code)/4]
	builder := spv.Builder{bound = words[3]-1, types = make(map[spv.Type_Key]u32), consts = make(map[spv.Const_Key]u32)}
	slots := make(map[u32]u32)
	samples := make(map[int]u32)
	used_slots: [FETCH_SLOTS]bool
	names_at, annotations_at, functions_at := len(words), len(words), len(words)
	for i := 5; i < len(words); i += int(words[i] >> 16) {
		op := spv.Op(words[i] & 0xffff)
		args := words[i+1:i+int(words[i] >> 16)]
		#partial switch op {
		case .ExtInstImport:
			if spv_string(args[1:]) == "GLSL.std.450" {builder.glsl = args[0]}
		case .TypeVoid, .TypeBool, .TypeInt, .TypeFloat, .TypeVector, .TypePointer, .TypeFunction:
			annotations_at = min(annotations_at, i)
			key := spv.Type_Key{op = op}
			if len(args)-1 <= len(key.a) {
				copy(key.a[:], args[1:])
				builder.types[key] = args[0]
			}
			if op == .TypeFloat && args[1] == 32 {builder.t_float = args[0]}
			if op == .TypeVector && args[1] == builder.t_float && args[2] == 4 {builder.t_vec[4] = args[0]}
		case .Constant:
			if len(args) == 3 {builder.consts[spv.Const_Key{type = args[0], n = 1, v = {args[2], 0, 0, 0}}] = args[1]}
		case .Decorate, .MemberDecorate:
			names_at = min(names_at, i)
			if op == .Decorate && args[1] == Dec_Binding && args[2] >= 100 && args[2] < 100+FETCH_SLOTS {
				slots[args[0]] = args[2]-100
			}
		case .Load, .CopyObject, .SampledImage, .Image:
			if slot, ok := slots[args[2]]; ok {slots[args[1]] = slot}
		case .ImageSampleImplicitLod, .ImageSampleExplicitLod, .ImageSampleProjImplicitLod, .ImageSampleProjExplicitLod, .ImageFetch:
			if slot, ok := slots[args[2]]; ok && args[0] == builder.t_vec[4] {
				samples[i] = slot
				used_slots[slot] = true
			}
		case .Function:
			functions_at = min(functions_at, i)
		}
	}
	if len(samples) == 0 {return code}
	if builder.glsl == 0 {
		builder.glsl = spv.id(&builder)
		ext := spv.str_words("GLSL.std.450")
		spv.emitv(&builder.imports, .ExtInstImport, {builder.glsl}, ext[:])
	}
	builder.t_uint = spv.type_get(&builder, .TypeInt, 32, 0)
	builder.t_bvec[4] = spv.type_get(&builder, .TypeVector, spv.type_get(&builder, .TypeBool), 4)
	block := spv.type_struct(&builder, spv.type_array(&builder, builder.t_vec[4], FETCH_SLOTS, 16))
	buffer := spv.global_var(&builder, .Uniform, block)
	spv.decorate(&builder, block, .Block)
	spv.member_decorate(&builder, block, 0, .Offset, 0)
	spv.decorate(&builder, buffer, .DescriptorSet, 0)
	spv.decorate(&builder, buffer, .Binding, FETCH_BINDING)
	spv.name(&builder, buffer, "CleanroomFetch")
	spv.member_name(&builder, block, 0, "fetch_scale")
	fn := fetch_function(&builder, buffer, stage)
	indices: [FETCH_SLOTS]u32
	for used, slot in used_slots {
		if used {indices[slot] = spv.const_u32(&builder, u32(slot))}
	}
	out := make([dynamic]u32, 0, len(words)+len(builder.body)+len(builder.globals)+100)
	append(&out, ..words[:5])
	for i := 5; i < len(words); i += int(words[i] >> 16) {
		instr := words[i:i+int(words[i] >> 16)]
		op := spv.Op(instr[0] & 0xffff)
		if op == .MemoryModel {append(&out, ..builder.imports[:])}
		if i == min(names_at, annotations_at) {append(&out, ..builder.debug[:])}
		if i == annotations_at {append(&out, ..builder.annotations[:])}
		if i == functions_at {append(&out, ..builder.globals[:])}
		if op == .EntryPoint && words[1] >= 0x10400 {
			append(&out, instr[0]+(1<<16))
			append(&out, ..instr[1:])
			append(&out, buffer)
		} else if slot, ok := samples[i]; ok {
			raw := spv.id(&builder)
			append(&out, instr[0], instr[1], raw)
			append(&out, ..instr[3:])
			spv.emit(&out, .FunctionCall, instr[1], instr[2], fn, raw, indices[slot])
		} else {
			append(&out, ..instr)
		}
	}
	append(&out, ..builder.body[:])
	out[3] = builder.bound+1
	return slice.clone(mem.slice_to_bytes(out[:]), result_allocator)
}
