package xenos

// The Xenos piecewise-linear degamma of a GPUSIGN_GAMMA fetch (Xenia PWLGammaToLinear: codes 0-63 slope 1/4, 64-95
// slope 1/2, 96-191 slope 1, 192-255 slope 2, in 10-bit units), componentwise on a vec4.
pwl_gamma_to_linear :: proc(b: ^Builder, gamma: u32) -> u32 {
	v4, bv := b.t_vec[4], b.t_bvec[4]
	k :: proc(b: ^Builder, v: f32) -> u32 {return const_splat(b, 4, v)}
	g := ext(b, v4, .NClamp, gamma, k(b, 0), k(b, 1)) // saturated, NaN to 0
	ge3 := op1(b, .FOrdGreaterThanEqual, bv, g, k(b, 192.0 / 255.0))
	scale32 := select(b, v4, ge3, k(b, 8.0 / 1024.0), k(b, 4.0 / 1024.0))
	offset32 := select(b, v4, ge3, k(b, -1024), k(b, -256))
	ge1 := op1(b, .FOrdGreaterThanEqual, bv, g, k(b, 64.0 / 255.0))
	scale10 := select(b, v4, ge1, k(b, 2.0 / 1024.0), k(b, 1.0 / 1024.0))
	offset10 := select(b, v4, ge1, k(b, -64), k(b, 0))
	ge2 := op1(b, .FOrdGreaterThanEqual, bv, g, k(b, 96.0 / 255.0))
	scale := select(b, v4, ge2, scale32, scale10)
	offset := select(b, v4, ge2, offset32, offset10)
	// linear = gamma * (255 * 1024) * scale + offset; linear += trunc(linear * scale); linear /= 1023
	lin := arith(b, .FAdd, v4, arith(b, .FMul, v4, arith(b, .VectorTimesScalar, v4, g, const_f32(b, 255.0 * 1024.0)), scale), offset)
	lin = arith(b, .FAdd, v4, lin, ext(b, v4, .Trunc, arith(b, .FMul, v4, lin, scale)))
	return arith(b, .VectorTimesScalar, v4, lin, const_f32(b, 1.0 / 1023.0))
}
