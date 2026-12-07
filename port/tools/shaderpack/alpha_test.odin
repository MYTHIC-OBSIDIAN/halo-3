package main

import "core:mem"
import "core:slice"
import spv "../xenos_spirv"

// Version 2 fragment specialization IDs. Keep in sync with vulkan_backend.cpp.
ALPHA_ENABLE_SPEC :: 0
ALPHA_CONTROL_SPEC :: 0x7e36

cleanroom_alpha_test_module :: proc(code: []u8) -> []u8 {
	result_allocator := context.allocator
	context.allocator = context.temp_allocator
	words := ([^]u32)(raw_data(code))[:len(code)/4]
	b := spv.Builder{bound = words[3]-1, types = make(map[spv.Type_Key]u32), consts = make(map[spv.Const_Key]u32)}
	locations := make(map[u32]bool)
	output_types := make(map[u32]u32)
	first_after_caps, first_type, first_function := 5, len(words), len(words)
	entry, target, vec4: u32
	has_demote := false
	for i := 5; i < len(words); i += int(words[i] >> 16) {
		n := int(words[i] >> 16)
		op := spv.Op(words[i] & 0xffff)
		args := words[i+1:i+n]
		if u16(op) >= 19 && u16(op) <= 39 {first_type = min(first_type, i)}
		#partial switch op {
		case .Capability:
			first_after_caps = i+n
			has_demote |= args[0] == 5379
		case .EntryPoint:
			if args[0] != 4 || entry != 0 {return code}
			entry = args[1]
		case .ExecutionMode:
			// Early fragment tests commit depth/stencil before the shader reaches demote.
			if args[0] == entry && args[1] == 9 {return code}
		case .Decorate:
			if args[1] == u32(spv.Decoration.Location) && args[2] == 0 {locations[args[0]] = true}
			if args[1] == u32(spv.Decoration.SpecId) && (args[2] == ALPHA_ENABLE_SPEC || args[2] == ALPHA_CONTROL_SPEC) {return code}
		case .TypeVoid, .TypeBool, .TypeInt, .TypeFloat, .TypeVector, .TypePointer, .TypeFunction:
			key := spv.Type_Key{op = op}
			copy(key.a[:], args[1:])
			b.types[key] = args[0]
			if op == .TypeVoid {b.t_void = args[0]}
			if op == .TypeFloat && args[1] == 32 {b.t_float = args[0]}
			if op == .TypeVector && args[1] == b.t_float && args[2] == 4 {vec4 = args[0]}
			if op == .TypePointer && args[1] == u32(spv.Storage_Class.Output) {output_types[args[0]] = args[2]}
		case .Variable:
			if args[2] == u32(spv.Storage_Class.Output) && args[1] in locations && output_types[args[0]] == vec4 && vec4 != 0 {
				if target != 0 {return code}
				target = args[1]
			}
		case .Function:
			first_function = min(first_function, i)
		}
	}
	if entry == 0 || target == 0 {return code}
	b.t_bool = spv.type_get(&b, .TypeBool)
	b.t_uint = spv.type_get(&b, .TypeInt, 32, 0)
	// DXC emits one full store for a standalone SV_Target0. Match the
	// final value on this path before Vulkan applies its exponent bias.
	store_at := 0
	for i := first_function; i < len(words); i += int(words[i] >> 16) {
		if spv.Op(words[i] & 0xffff) == .Store && words[i+1] == target {
			if store_at != 0 {return code}
			store_at = i
		}
	}
	if store_at == 0 {return code}
	fn_type := spv.type_get(&b, .TypeFunction, b.t_void, b.t_float)
	enabled := spv.spec_bool(&b, ALPHA_ENABLE_SPEC, false)
	control := spv.spec_u32(&b, ALPHA_CONTROL_SPEC, 7)
	fn := spv.id(&b)
	spv.op0(&b, .Function, b.t_void, fn, 0, fn_type)
	alpha := spv.op1(&b, .FunctionParameter, b.t_float)
	spv.op0(&b, .Label, spv.id(&b))
	test := spv.if_begin(&b, enabled)
	bits := spv.op1(&b, .BitwiseAnd, b.t_uint, control, spv.const_u32(&b, 7))
	byte := spv.op1(&b, .ShiftRightLogical, b.t_uint, control, spv.const_u32(&b, 8))
	ref := spv.op1(&b, .ConvertUToF, b.t_float, byte)
	ref = spv.op1(&b, .FMul, b.t_float, ref, spv.const_f32(&b, 1.0/255.0))
	pass := spv.op1(&b, .IEqual, b.t_bool, bits, spv.const_u32(&b, 7))
	for cmp, i in ([3]spv.Op{.FOrdLessThan, .FOrdEqual, .FOrdGreaterThan}) {
		mask := spv.op1(&b, .BitwiseAnd, b.t_uint, bits, spv.const_u32(&b, u32(1<<u32(i))))
		active := spv.op1(&b, .INotEqual, b.t_bool, mask, spv.const_u32(&b, 0))
		order := spv.op1(&b, cmp, b.t_bool, alpha, ref)
		accept := spv.op1(&b, .LogicalAnd, b.t_bool, active, order)
		pass = spv.op1(&b, .LogicalOr, b.t_bool, accept, pass)
	}
	reject := spv.if_begin(&b, spv.op1(&b, .LogicalNot, b.t_bool, pass))
	spv.op0(&b, .DemoteToHelperInvocation)
	spv.if_end(&b, reject)
	spv.if_end(&b, test)
	spv.op0(&b, .Return)
	spv.op0(&b, .FunctionEnd)

	out := make([dynamic]u32, 0, len(words)+len(b.body)+len(b.globals)+32)
	append(&out, ..words[:5])
	for i := 5; i < len(words); i += int(words[i] >> 16) {
		instr := words[i:i+int(words[i] >> 16)]
		if i == first_after_caps && !has_demote {
			spv.emit(&out, .Capability, 5379)
			extension := spv.str_words("SPV_EXT_demote_to_helper_invocation")
			spv.emitv(&out, .Extension, {}, extension[:])
		}
		if i == first_type {append(&out, ..b.annotations[:])}
		if i == first_function {append(&out, ..b.globals[:])}
		if i == store_at {
			value := spv.id(&b)
			spv.emit(&out, .CompositeExtract, b.t_float, value, instr[2], 3)
			spv.emit(&out, .FunctionCall, b.t_void, spv.id(&b), fn, value)
		}
		append(&out, ..instr)
	}
	append(&out, ..b.body[:])
	out[3] = b.bound+1
	return slice.clone(mem.slice_to_bytes(out[:]), result_allocator)
}
