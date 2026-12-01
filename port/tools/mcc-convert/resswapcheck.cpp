// Swaps one resource's required segment with the port's resource walker (port/data/resource_swap.cpp), as the game
// does when the page is read: argv: map, resource index, segment file (BE), output file.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "cache_swap.h"
#include "resource_swap.h"
int main(int argc, char **argv)
{
    FILE *f = fopen(argv[1], "rb");
    std::vector<unsigned char> hdr(0x3000);
    fread(hdr.data(), 1, 0x3000, f);
    port_cache_swap_header(hdr.data());
    unsigned int total, sec2_addr, sec2_off;
    memcpy(&total, &hdr[0x18], 4); memcpy(&sec2_addr, &hdr[0x47c + 16], 4); memcpy(&sec2_off, &hdr[0x46c + 8], 4);
    std::vector<unsigned char> tags(total);
    fseek(f, sec2_addr + sec2_off, SEEK_SET);
    fread(tags.data(), 1, total, f);
    fclose(f);
    s_port_cache_swap_stats st; memset(&st, 0, sizeof(st));
    if (!port_cache_swap_tags(hdr.data(), tags.data(), 1, &st)) { printf("tag swap failed\n"); return 1; }
    s_port_resource_zone_view view;
    if (!port_resource_zone_view_init(hdr.data(), tags.data(), &view)) { printf("view failed\n"); return 1; }
    FILE *s = fopen(argv[3], "rb"); fseek(s, 0, SEEK_END); long n = ftell(s); fseek(s, 0, SEEK_SET);
    std::vector<unsigned char> seg(n); fread(seg.data(), 1, n, s); fclose(s);
    s_port_resource_swap_stats rs; memset(&rs, 0, sizeof(rs));
    int ok = port_resource_swap_paged_data(&view, (unsigned)atoi(argv[2]), seg.data(), (unsigned)n, NULL, 0, 1, &rs);
    printf("ok=%d resources=%u paged_blocks=%u elements=%u bounds=%u layout=%u\n", ok, rs.resources, rs.paged_blocks,
           rs.paged_elements, rs.bounds_errors, rs.layout_errors);
    FILE *o = fopen(argv[4], "wb"); fwrite(seg.data(), 1, n, o); fclose(o);
    return ok ? 0 : 1;
}
