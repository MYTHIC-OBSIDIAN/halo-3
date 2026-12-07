#ifdef FX_TRAIL
#define FX_PLANES 8
#else
#define FX_PLANES 11
#endif
void fetch_fields(float id, out float4 f[FX_PLANES])
{
    float4 center, velocity, randomA, misc, blend, life, tint, birth;
#ifdef FX_TRAIL
    asm {
        vfetch center, id, position0
        vfetch velocity, id, position1
        vfetch randomA, id, position2
        vfetch misc, id, texcoord0
        vfetch blend, id, texcoord2
        vfetch life, id, texcoord3
        vfetch tint, id, color0
        vfetch birth, id, color1
    };
    f[3] = misc; f[4] = float4(blend.xyz, 0); f[5] = float4(life.xy, 0, 0);
    f[6] = tint; f[7] = birth;
#else
    float4 randomB, animation, palette, axis;
    asm {
        vfetch center, id, position1
        vfetch velocity, id, position2
        vfetch randomA, id, position3
        vfetch randomB, id, position4
        vfetch misc, id, texcoord2
        vfetch life, id, texcoord3
        vfetch animation, id, texcoord4
        vfetch palette, id, texcoord5
        vfetch axis, id, normal1
        vfetch tint, id, color0
        vfetch birth, id, color1
    };
    f[3] = randomB; f[4] = misc; f[5] = life;
    f[6] = float4(animation.xy, 0, 0); f[7] = float4(palette.xy, 0, 0);
    f[8] = float4(axis.xyz, 0); f[9] = tint; f[10] = birth;
#endif
    f[0] = center; f[1] = velocity; f[2] = randomA;
}
