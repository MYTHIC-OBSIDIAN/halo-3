// A property selects two segmented curves and an optional state modifier.
// Each curve owns four registers per segment. Knots share a final value range.
struct CurveKnot { float4 domain, limits, coeff, params; };
#ifdef pc
FX_VK(FX_PROPERTY_VK) cbuffer FX_PROPERTY_BUFFER : register(FX_PROPERTY_SLOT)
{
    float4 properties[FX_PROPERTY_COUNT];
    CurveKnot knots[25];
    float4 ramp[8];
};
#define FX_BITS(v, lo, hi) ((uint(v) >> (lo)) & ((1u << ((hi)-(lo)))-1u))
#else
CurveKnot knots[25] : register(FX_CURVE_REGISTER);
float4 ramp[8] : register(FX_RAMP_REGISTER);
float4 properties[FX_PROPERTY_COUNT] : register(FX_PROPERTY_REGISTER);
// All packed words fit in the 22 integer bits carried by the game format.
float packed_field(float word, int start, int end)
{
    if (start > 0) word = floor(word / (1 << start));
    if (end == 22) return word;
    float span = 1 << (end - start);
    return frac(word / span) * span;
}
#define FX_BITS(v, lo, hi) packed_field(v, lo, hi)
#endif

#include "transition.hlsli"
static const float fxLast = 1.0 - 0.00001;

float periodic_shape(int mode, float x)
{
    if (mode == 0) return 1;
    if (mode == 1) return 0;
    float angle = fxTau * x;
    if (mode == 2 || mode == 3) return 0.5 * (cos(angle) + 1);
    if (mode == 4 || mode == 5) return x < 0.5 ? 2*x : 2-2*x;
    if (mode == 8) return frac(pow(2.0, x) * 10000);
    if (mode == 9 || mode == 10)
    {
        float mainPhase = mode == 9 ? angle / 4 : angle;
        float weight = mode == 9 ? 1 : 0.5;
        return 1 + 0.5 * (cos(mainPhase) * sin(angle / 2)
            + weight * cos(angle / 7) * cos(4 * angle)
            + weight * sin(angle / 4) * cos(7 * angle));
    }
    return x;
}

float curve_segment(CurveKnot k, float x)
{
    float mode = k.domain.x;
    if (mode == 0) return x;
    if (mode == 1) return k.coeff.x;
    if (mode == 2) return transition_shape(k.coeff.x, x) * (k.params.y-k.params.x) + k.params.x;
    if (mode == 3) return periodic_shape(k.coeff.x, frac(x * k.params.x + k.params.y)) * (k.params.w-k.params.z) + k.params.z;
    if (mode == 4) return x * k.coeff.x + k.coeff.y;
    if (mode == 9) return pow(x, k.coeff.z) * (k.coeff.y-k.coeff.x) + k.coeff.x;
    return dot(k.coeff, float4(x * (x*x), x*x, x, 1));
}

float curve_value(int base, float x)
{
    x = saturate(x);
    int selected = base;
    bool searching = true;
    [unroll] for (int j = 0; j < 4; ++j)
        if (searching && x <= knots[base+j].domain.y)
        {
            selected = base + j;
            searching = false;
        }
    float result = curve_segment(knots[selected], x);
    float4 limits = knots[base].limits;
    if (FX_BITS(limits.x, 3, 4) && result > limits.y) result += limits.z - limits.y;
    if (FX_BITS(limits.x, 2, 3)) result = saturate(result);
    return result;
}

struct CurveInput { float age; float4 randomA, randomB; float birth; };

float input_value(int channel, CurveInput source)
{
    if (channel == 0) return source.age;
#ifdef FX_BEAM
    if (channel == 1) return source.age * emitter[7].x;
#elif defined(FX_TRAIL)
    if (channel >= 2 && channel <= 5) return source.randomA[channel - 2];
#elif defined(FX_PARTICLE)
    if (channel >= 4 && channel <= 7) return source.randomA[channel-4];
    if (channel >= 21 && channel <= 24) return source.randomB[channel-21];
    if (channel == 10) return source.birth;
#endif
    return emitter[FX_INPUT_OFFSET + channel].x;
}

float property_value(int id, CurveInput source)
{
    float4 p = properties[id];
    if (FX_BITS(p.y,21,22)) return p.x;
    int green = FX_BITS(p.z,17,22);
    int red = FX_BITS(p.y,0,5);
    float x = input_value(FX_BITS(p.w,17,22), source);
    float a = curve_value(green, x);
    if (red != 0) a = lerp(a, curve_value(red,x), input_value(FX_BITS(p.y,5,10), source));
    float result = lerp(knots[green].domain.z, knots[green].domain.w, a);
    int modifier = FX_BITS(p.z,0,2);
    if (modifier != 0)
    {
        float m = input_value(FX_BITS(p.z,2,7), source);
        result = modifier == 1 ? result + m : result * m;
    }
    return result;
}

float3 ramp_direction(float3 v)
{
#ifdef pc
    float d2 = dot(v,v);
    if (d2 <= 0) return 0;
    return v * rsqrt(d2);
#else
    return normalize(v);
#endif
}

float3 property_ramp(int id, float x, bool spherical)
{
    float code = properties[id].w;
    int first = FX_BITS(code,0,3);
    int count = FX_BITS(code,3,6) - first;
    if (count <= 0) return ramp[first].xyz;
    int segment = floor(saturate(x) * count * fxLast);
    float t = x * count * fxLast - segment;
    float3 a = ramp[first + segment].xyz;
    float3 b = ramp[first + segment + 1].xyz;
    if (!spherical) return lerp(a,b,t);
    float c = min(dot(ramp_direction(a), ramp_direction(b)), fxLast);
    float angle = acos(c);
    return (sin((1-t)*angle)*a + sin(t*angle)*b) / sqrt(1-c*c);
}
