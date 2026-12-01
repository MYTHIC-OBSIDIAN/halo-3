// Runs the port's own tag-section converter (port/data/cache_swap.cpp) over a map file: every block, reference,
// function and resource control structure of every tag walked as the game walks them when it loads the map.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "cache_swap.h"
int main(int argc, char **argv)
{
    FILE *f = fopen(argv[1], "rb");
    if (!f) { perror(argv[1]); return 2; }
    std::vector<unsigned char> hdr(0x3000);
    fread(hdr.data(), 1, 0x3000, f);
    port_cache_swap_header(hdr.data());
    unsigned int tags_offset_addr, total, base, off;
    memcpy(&tags_offset_addr, &hdr[0x14], 4); memcpy(&total, &hdr[0x18], 4); memcpy(&base, &hdr[0x2e8], 4);
    unsigned int sec2_addr, sec2_off; memcpy(&sec2_addr, &hdr[0x47c + 16], 4); memcpy(&sec2_off, &hdr[0x46c + 8], 4);
    off = sec2_addr + sec2_off;
    std::vector<unsigned char> tags(total);
    fseek(f, off, SEEK_SET);
    size_t got = fread(tags.data(), 1, total, f);
    fclose(f);
    printf("tags at file 0x%x, 0x%x bytes (read 0x%zx), base 0x%x\n", off, total, got, base);
    s_port_cache_swap_stats st; memset(&st, 0, sizeof(st));
    int ok = port_cache_swap_tags(hdr.data(), tags.data(), 1, &st);
    printf("ok=%d groups=%u instances=%u swapped=%u null=%u unknown_group=%u blocks=%u interops=%u functions=%u "
           "phmo_mopps=%u mesh_mopps=%u zone_resources=%u bounds_errors=%u\n", ok, st.group_count, st.instance_count,
           st.swapped_instances, st.null_instances, st.unknown_group_instances, st.swapped_blocks, st.swapped_interops,
           st.swapped_functions, st.swapped_phmo_mopps, st.swapped_mesh_mopps, st.swapped_zone_resources, st.bounds_errors);
    if (st.bounds_errors)
        printf("first error: tag %u group %08x va/value 0x%x struct %u field +0x%x\n", st.first_error_tag_index,
               st.first_error_fourcc, st.first_error_va, st.first_error_struct_idx, st.first_error_field_off);
    return ok ? 0 : 1;
}
// resource_swap.cpp's page index: not needed to walk the tags
void port_resource_invalidate_page_index(const void *) {}
void port_resource_register_page_index(const void *, const void *) {}
