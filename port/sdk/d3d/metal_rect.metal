#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 position, color; };
struct Fetch { device const Vertex *vertices; };
struct Varyings { float4 position [[position]]; float4 color; };

// Three post-transform Xenos vertices produce two Metal triangles. The
// longest xy edge is the diagonal, as in xenos_spirv/helper_rect_gs.
vertex Varyings h3_rect(uint vid [[vertex_id]], constant Fetch &fetch [[buffer(0)]])
{
    device const Vertex *p = fetch.vertices + (vid / 6) * 3;
    float2 ab = p[1].position.xy - p[0].position.xy;
    float2 bc = p[2].position.xy - p[1].position.xy;
    float2 ca = p[0].position.xy - p[2].position.xy;
    float x = dot(bc, bc), y = dot(ca, ca), z = dot(ab, ab);
    uint a = (x > y && x > z) ? 0 : (y > z ? 1 : 2);
    uint b = (a + 1) % 3, c = (a + 2) % 3;
    constexpr uint triangle[6] = {0, 1, 2, 2, 1, 3};
    uint corner = triangle[vid % 6];
    if (corner < 3) {
        uint i = (a + corner) % 3;
        return {p[i].position, p[i].color};
    }
    return {p[b].position - p[a].position + p[c].position,
            p[b].color - p[a].color + p[c].color};
}

fragment float4 h3_rect_color(Varyings v [[stage_in]]) { return v.color; }
