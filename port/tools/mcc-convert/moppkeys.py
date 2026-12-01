"""Shape keys in structure-BSP MOPP code.

The 360 game reads a BSP shape key as index | sub << 16 | type << 29 (physics/havok_shape_key.h): type 1 a
collision-BSP surface (sub = its soft-surface sink layer, 0-4, or 5 for none), type 2 an instanced-geometry
instance. MCC's BSP MOPPs put type 1's sub at bit 26 (0x34000000 | surface = sub 5); type 2 keys are the same. The game
read sub 0x1400 from an MCC key, so the BSP floor collided as no surface and players fell through it. The high bits
only ever come from absolute operands (TERM_REOFFSET32 0x0b sets the key base; TERM32 0x53 is a whole key), so each
is rewritten in place. Every instruction reached by walking the tree is visited once."""

FIXED = {0: 1, 1: 4, 2: 4, 3: 4, 4: 4, 5: 2, 6: 3, 7: 4, 9: 2, 0xa: 3, 0xb: 5, 0x50: 2, 0x51: 3, 0x52: 4, 0x53: 5}


def instructions(code):
    """offsets of every instruction reachable in a MOPP tree"""
    seen, stack, n = set(), [0], len(code)
    while stack:
        pc = stack.pop()
        while 0 <= pc < n and pc not in seen:
            seen.add(pc); c = code[pc]
            if 0x10 <= c <= 0x1c: stack.append(pc + 4); pc = pc + 4 + code[pc + 3]
            elif 0x20 <= c <= 0x22: stack.append(pc + 3); pc = pc + 3 + code[pc + 2]
            elif 0x23 <= c <= 0x25:
                stack.append(pc + 7 + (code[pc + 3] << 8) + code[pc + 4]); pc = pc + 7 + (code[pc + 5] << 8) + code[pc + 6]
            elif 0x26 <= c <= 0x28: pc += 3
            elif 0x29 <= c <= 0x2b: pc += 7
            elif c == 5: pc += 2 + code[pc + 1]
            elif c == 6: pc += 3 + (code[pc + 1] << 8) + code[pc + 2]
            elif c == 7: pc += 4 + (code[pc + 1] << 16) + (code[pc + 2] << 8) + code[pc + 3]
            elif c in (1, 2, 3, 4, 9, 0xa, 0xb): pc += FIXED[c]
            elif 0x60 <= c <= 0x63: pc += 2
            elif 0x64 <= c <= 0x67: pc += 3
            elif 0x68 <= c <= 0x6b: pc += 5
            elif c == 0 or 0x30 <= c <= 0x53: break
            else: raise ValueError('MOPP opcode %#x at %#x' % (c, pc))
    return seen


def mcc_key_to_360(key):
    if key >> 29 != 1: return key
    index = key & 0x3ffffff
    if index > 0xffff: raise ValueError('BSP surface key %#x: index past 16 bits' % key)
    return (1 << 29) | (((key >> 26) & 7) << 16) | index


def convert_bsp_mopp(code):
    """MCC structure-BSP MOPP code with its surface keys in the 360 layout; returns (code, keys rewritten)"""
    out = bytearray(code); n = 0
    for pc in sorted(instructions(code)):
        if code[pc] in (0x0b, 0x53):
            v = int.from_bytes(code[pc + 1:pc + 5], 'big'); w = mcc_key_to_360(v)
            if w != v: out[pc + 1:pc + 5] = w.to_bytes(4, 'big'); n += 1
    return bytes(out), n
