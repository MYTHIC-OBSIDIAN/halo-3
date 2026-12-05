// PC: HD Assets (Settings > Graphics). High-resolution textures for the weapons and vehicles, drawn in place of the
// game's own wherever those bitmaps are used: campaign, multiplayer and every other map that has them.
//
// The textures come from bin/hd/hd_assets.pack (port/tools/hd-assets/build_pack.py: a texture pack's art, each texture
// named by the Halo 3 bitmap it replaces and laid out as the 360 lays out a bitmap: untiled, level 0 apart from its
// mips). bitmap_group_get_xenon_hardware_format asks port_hd_assets_texture for every bitmap it hands out; with the
// setting on and the pack holding a texture for that bitmap, the answer is the pack's texture header, which the
// renderer converts and caches as it does any other. The setting is read once a frame, so turning it on or off
// applies on the next frame.
//
// A map's tags are named in its cache file (the tag name table the game itself never loads): the names are read from
// the file the map was loaded from (d:\maps\<map>.map, or a content package's) when a map is first asked about, and
// each bitmap tag the pack has a texture for noted by its index. A texture is read from the pack the first time a map
// asks for it and kept (in memory below 4 GB, which the
// renderer addresses texture data in) for the rest of the run; the largest are 5.6 MB, the pack 300 MB in all.

#include <xtl.h>
#include <xgraphics.h>
#include <stdlib.h>
#include <string.h>
#include "cache/cache_file_header.h"
#include "runtime/port_config.h"
#include "kernel/storage.h"
extern "C" {
#include "kernel/storage_host.h" // C, without a C++ guard
}

namespace {

const unsigned long k_entry_size = 192;
const unsigned long k_name_size = 160;
const unsigned long k_maximum_entries = 256;

struct s_pack_entry {
    char name[k_name_size];
    unsigned long d3d_format;
    unsigned short width, height;
    unsigned char levels;
    unsigned long mip_size, base_size;
    unsigned long long offset;
    D3DTexture *texture;  // made the first time it is asked for
    bool failed;          // its data could not be read or placed: never tried again
};

struct s_hd_assets {
    volatile LONG lock;
    bool opened, available;
    void *file;
    unsigned long entry_count;
    s_pack_entry *entries;
    D3DTexture *headers;           // the texture headers, below 4 GB (c_rasterizer_texture_ref holds 32 bits)
    unsigned long headers_used;
    // the map whose tags `slots` names: by its cache header and that header's checksum and name
    const void *map_header;
    long map_checksum;
    char map_name[32];
    long tag_count;
    short *slots;                  // by absolute tag index: the pack entry, or -1
    char *names;                   // the map's tag name buffer, and each tag's offset in it (for the streaming log)
    unsigned long names_size;
    unsigned long *name_offsets;
    long frame;
    bool enabled;
};

s_hd_assets g_hd;

unsigned long load_be32(const unsigned char *p)
{
    return ((unsigned long)p[0] << 24) | ((unsigned long)p[1] << 16) | ((unsigned long)p[2] << 8) | p[3];
}

unsigned long load_le32(const unsigned char *p)
{
    return ((unsigned long)p[3] << 24) | ((unsigned long)p[2] << 16) | ((unsigned long)p[1] << 8) | p[0];
}

void lock() { while (InterlockedCompareExchange(&g_hd.lock, 1, 0) != 0) {} }
void unlock() { InterlockedExchange(&g_hd.lock, 0); }

// bin/hd/hd_assets.pack beside the game (HALO3_HD_ASSETS_PACK names another): its table of textures
void open_pack()
{
    g_hd.opened = true;
    char path[PORT_STORAGE_PATH];
    const char *override_path = getenv("HALO3_HD_ASSETS_PACK");
    if (override_path && override_path[0]) {
        if (strlen(override_path) >= sizeof(path)) return;
        strcpy(path, override_path);
    } else {
        if (!port_host_executable_directory(path, sizeof(path))) return;
        const unsigned long length = (unsigned long)strlen(path);
        static const char k_relative[] = { 'h', 'd', PORT_HOST_SEPARATOR, 'h', 'd', '_', 'a', 's', 's', 'e', 't', 's', '.',
                                           'p', 'a', 'c', 'k', 0 };
        if (length + 1 + sizeof(k_relative) > sizeof(path)) return;
        if (length && path[length - 1] != PORT_HOST_SEPARATOR) { path[length] = PORT_HOST_SEPARATOR; path[length + 1] = 0; }
        strcat(path, k_relative);
    }
    void *file = 0;
    unsigned long long size = 0;
    if (port_host_open_read(path, &file, &size) != 0) return;
    unsigned char header[16];
    if (size < sizeof(header) || port_host_read_at(file, 0, header, sizeof(header)) != 0 ||
        memcmp(header, "H3HD", 4) != 0 || load_le32(header + 4) != 1) {
        port_host_close(file, 0);
        return;
    }
    const unsigned long count = load_le32(header + 8);
    if (count == 0 || count > k_maximum_entries) { port_host_close(file, 0); return; }
    unsigned char *table = (unsigned char *)malloc(count * k_entry_size);
    s_pack_entry *entries = (s_pack_entry *)calloc(count, sizeof(s_pack_entry));
    D3DTexture *headers = (D3DTexture *)XPhysicalAlloc((count * sizeof(D3DTexture) + 4095) & ~4095ul, ~(ULONG_PTR)0, 4096,
                                                       PAGE_READWRITE);
    if (!table || !entries || !headers || port_host_read_at(file, 16, table, count * k_entry_size) != 0) {
        free(table); free(entries);
        if (headers) XPhysicalFree(headers);
        port_host_close(file, 0);
        return;
    }
    for (unsigned long i = 0; i < count; i++) {
        const unsigned char *e = table + i * k_entry_size;
        s_pack_entry &entry = entries[i];
        memcpy(entry.name, e, k_name_size);
        entry.name[k_name_size - 1] = 0;
        entry.d3d_format = load_le32(e + 160);
        entry.width = (unsigned short)(e[164] | (e[165] << 8));
        entry.height = (unsigned short)(e[166] | (e[167] << 8));
        entry.levels = e[168];
        entry.mip_size = load_le32(e + 172);
        entry.base_size = load_le32(e + 176);
        entry.offset = (unsigned long long)load_le32(e + 180) | ((unsigned long long)load_le32(e + 184) << 32);
        const unsigned long long end = ((entry.offset + entry.mip_size + 4095) & ~4095ull) + entry.base_size;
        entry.failed = entry.width == 0 || entry.height == 0 || entry.levels < 2 || entry.levels > 13 ||
                       entry.mip_size == 0 || entry.base_size == 0 || end > size;
    }
    free(table);
    g_hd.file = file;
    g_hd.entries = entries;
    g_hd.entry_count = count;
    g_hd.headers = headers;
    g_hd.available = true;
}

// The pack entry named `name` (a tag name as the cache file spells it), or -1
short entry_named(const char *name)
{
    for (unsigned long i = 0; i < g_hd.entry_count; i++)
        if (strcmp(g_hd.entries[i].name, name) == 0)
            return (short)i;
    return -1;
}

// Notes, for the map `header` belongs to, which of its tags the pack has textures for: from the tag name table of its
// cache file (d:\maps\<name>.map; big-endian, as the 360 wrote it)
void read_map_names(const s_cache_file_header *header)
{
    free(g_hd.slots);
    free(g_hd.names);
    free(g_hd.name_offsets);
    g_hd.slots = 0;
    g_hd.names = 0;
    g_hd.name_offsets = 0;
    g_hd.tag_count = 0;
    g_hd.map_header = header;
    g_hd.map_checksum = header->checksum;
    memcpy(g_hd.map_name, header->name, sizeof(g_hd.map_name));
    g_hd.map_name[sizeof(g_hd.map_name) - 1] = 0;

    // the file the game loaded it from (the header's source path: d:\maps\<map>.map, or a downloadable content
    // package's, as the converted maps are), else d:\maps\<map>.map
    char xbox_path[256];
    void *file = 0;
    unsigned long long size = 0;
    bool opened = false;
    for (int attempt = 0; attempt < 2 && !opened; attempt++) {
        if (attempt == 0) {
            if (!header->source_path[0] || memchr(header->source_path, 0, sizeof(header->source_path)) == 0) continue;
            strcpy(xbox_path, header->source_path);
        } else {
            if (!g_hd.map_name[0]) continue;
            strcpy(xbox_path, "d:\\maps\\");
            strcat(xbox_path, g_hd.map_name);
            strcat(xbox_path, ".map");
        }
        char path[PORT_STORAGE_PATH];
        unsigned long error = 0;
        opened = port_storage_path(xbox_path, PORT_STORAGE_READ, path, &error) && port_host_open_read(path, &file, &size) == 0;
    }
    if (!opened) return;
    unsigned char head[0x480];
    if (size < sizeof(head) || port_host_read_at(file, 0, head, sizeof(head)) != 0 || memcmp(head, "head", 4) != 0) {
        port_host_close(file, 0);
        return;
    }
    const unsigned long count = load_be32(head + 0x2b4);
    const unsigned long section = load_be32(head + 0x46c);  // the tag name table's offsets are from this section
    const unsigned long buffer_offset = load_be32(head + 0x2b8) + section;
    const unsigned long buffer_size = load_be32(head + 0x2bc);
    const unsigned long indices_offset = load_be32(head + 0x2c0) + section;
    if (count == 0 || count > 0x10000 || buffer_size == 0 || buffer_size > 0x4000000 ||
        (unsigned long long)indices_offset + count * 4ull > size || (unsigned long long)buffer_offset + buffer_size > size) {
        port_host_close(file, 0);
        return;
    }
    unsigned char *indices = (unsigned char *)malloc(count * 4);
    char *names = (char *)malloc(buffer_size + 1);
    short *slots = (short *)malloc(count * sizeof(short));
    if (indices && names && slots && port_host_read_at(file, indices_offset, indices, count * 4) == 0 &&
        port_host_read_at(file, buffer_offset, names, buffer_size) == 0) {
        names[buffer_size] = 0;
        unsigned long *offsets = (unsigned long *)indices; // in place: host order
        for (unsigned long i = 0; i < count; i++) {
            const unsigned long o = load_be32(indices + i * 4);
            slots[i] = o < buffer_size ? entry_named(names + o) : -1;
            offsets[i] = o < buffer_size ? o : buffer_size;
        }
        g_hd.slots = slots;
        g_hd.names = names;
        g_hd.names_size = buffer_size;
        g_hd.name_offsets = offsets;
        g_hd.tag_count = (long)count;
        slots = 0;
        names = 0;
        indices = 0;
    }
    free(indices);
    free(names);
    free(slots);
    port_host_close(file, 0);
}

// The entry's texture: its data read into memory below 4 GB (the mips, then level 0 in an allocation of its own, as
// the 360 keeps a large bitmap's) and a texture header made for it, as the XDK makes one
D3DTexture *make_texture(s_pack_entry &entry)
{
    void *mips = XPhysicalAlloc((entry.mip_size + 4095) & ~4095ul, ~(ULONG_PTR)0, 4096, PAGE_READWRITE);
    void *base = XPhysicalAlloc((entry.base_size + 4095) & ~4095ul, ~(ULONG_PTR)0, 4096, PAGE_READWRITE);
    const unsigned long long base_offset = (entry.offset + entry.mip_size + 4095) & ~4095ull;
    if (!mips || !base || port_host_read_at(g_hd.file, entry.offset, mips, entry.mip_size) != 0 ||
        port_host_read_at(g_hd.file, base_offset, base, entry.base_size) != 0) {
        if (mips) XPhysicalFree(mips);
        if (base) XPhysicalFree(base);
        entry.failed = true;
        return 0;
    }
    D3DTexture *texture = &g_hd.headers[g_hd.headers_used++];
    XGSetTextureHeaderEx(entry.width, entry.height, entry.levels, 0, (D3DFORMAT)entry.d3d_format, 0, 0, 0, 0, 0, texture,
                         0, 0);
    XGOffsetBaseTextureAddress(texture, base, mips);
    entry.texture = texture;
    return texture;
}

} // namespace

// The pack's texture for bitmap `bitmap_index` of bitmap tag `tag_index` when HD Assets is on, or null: the game's own
extern "C" D3DBaseTexture *port_hd_assets_texture(long tag_index, long bitmap_index, const s_cache_file_header *header,
                                                  long frame)
{
    if (bitmap_index != 0 || tag_index == -1 || !header)
        return 0;
    if (g_hd.frame != frame || !g_hd.opened) {
        // once a frame; a stale answer for a frame changes nothing that matters
        g_hd.enabled = port_config_hd_assets() != 0;
        g_hd.frame = frame;
    }
    if (!g_hd.enabled || (g_hd.opened && !g_hd.available))
        return 0;
    D3DBaseTexture *result = 0;
    lock();
    if (!g_hd.opened)
        open_pack();
    if (g_hd.available) {
        if (g_hd.map_header != header || g_hd.map_checksum != header->checksum ||
            strncmp(g_hd.map_name, header->name, sizeof(g_hd.map_name) - 1) != 0)
            read_map_names(header);
        const long absolute = tag_index & 0xffff;
        const short slot = absolute < g_hd.tag_count ? g_hd.slots[absolute] : (short)-1;
        if (slot >= 0) {
            s_pack_entry &entry = g_hd.entries[slot];
            result = entry.texture ? entry.texture : entry.failed ? 0 : make_texture(entry);
        }
    }
    unlock();
    return result;
}

// ---- streaming log (temporary diagnostics: the carbine's first-person glyphs drawn from their half-resolution level)
// halo3.log lines, prefixed [streaming]: each bitmap first bound without its full-resolution (optional) level, and when
// that level arrives; the first-person prediction's weapon models and whether the resource lookup knows them.

#include <stdio.h>
#include "../../sdk/d3d/d3d_port_texture.h"

namespace {
unsigned char *g_stream_state;     // by absolute tag index: 0 unseen, 1 bound without level 0, 2 bound with it
long g_stream_count;
const void *g_stream_header;
long g_stream_lines;
unsigned long g_stream_start;

void ensure_names(const s_cache_file_header *header)
{
    if (g_hd.map_header != header || g_hd.map_checksum != header->checksum ||
        strncmp(g_hd.map_name, header->name, sizeof(g_hd.map_name) - 1) != 0)
        read_map_names(header);
}

const char *tag_name(long tag_index)
{
    const long absolute = tag_index & 0xffff;
    if (tag_index == -1 || !g_hd.names || absolute >= g_hd.tag_count) return "?";
    return g_hd.names + g_hd.name_offsets[absolute];
}

double seconds()
{
    return (GetTickCount() - g_stream_start) / 1000.0;
}
} // namespace

extern "C" void port_streaming_log_bitmap(long tag_index, const void *texture, const s_cache_file_header *header)
{
    if (!texture || !header || tag_index == -1 || g_stream_lines > 3000) return;
    s_port_d3d_texture_source source;
    if (!port_d3d_texture_get_source(texture, &source) || source.desc.levels < 2) return;
    const unsigned char state = source.base ? 2 : source.mip ? 1 : 0;
    if (!state) return;
    lock();
    static long s_checksum;
    if (g_stream_header != header || s_checksum != header->checksum) {
        g_stream_header = header;
        s_checksum = header->checksum;
        free(g_stream_state);
        g_stream_state = (unsigned char *)calloc(0x10000, 1);
        if (!g_stream_start) g_stream_start = GetTickCount();
        fprintf(stderr, "[streaming] %.1fs map %s (%s)\n", seconds(), header->name, header->source_path);
    }
    const long absolute = tag_index & 0xffff;
    if (g_stream_state && g_stream_state[absolute] != state) {
        const unsigned char was = g_stream_state[absolute];
        g_stream_state[absolute] = state;
        ensure_names(header);
        const char *name = tag_name(tag_index);
        // weapons, vehicles and the first-person arms only: the rest is noise for this question
        const bool wanted = strncmp(name, "objects\\weapons\\", 16) == 0 || strncmp(name, "objects\\vehicles\\", 17) == 0 ||
                            strstr(name, "\\fp\\") != 0;
        if (wanted && (state == 1 || was == 1)) {
            fprintf(stderr, "[streaming] %.1fs %s %s (%ux%u, %u levels)\n", seconds(),
                    state == 1 ? "half-res" : "full-res now", name, source.desc.width,
                    source.desc.height, source.desc.levels);
            fflush(stderr);
            g_stream_lines++;
        }
    }
    unlock();
}

extern "C" void port_streaming_log_first_person(long model_tag, long handle, int has_handle, int weapon_slot)
{
    static long last_tag[2] = { -2, -2 }, last_handle[2], last_has[2];
    if (weapon_slot < 0 || weapon_slot > 1 || g_stream_lines > 3000) return;
    if (last_tag[weapon_slot] == model_tag && last_handle[weapon_slot] == handle && last_has[weapon_slot] == has_handle)
        return;
    last_tag[weapon_slot] = model_tag; last_handle[weapon_slot] = handle; last_has[weapon_slot] = has_handle;
    lock();
    const s_cache_file_header *header = (const s_cache_file_header *)g_stream_header;
    if (header && model_tag != -1) ensure_names(header);
    fprintf(stderr, "[streaming] %.1fs first-person prediction, weapon %d: model %s (%08lx) lookup slot %08lx, %s\n",
            seconds(), weapon_slot, model_tag == -1 ? "none" : tag_name(model_tag), (unsigned long)model_tag,
            (unsigned long)handle, handle == -1 ? "not in the prediction table" : has_handle ? "already active (skipped)" :
            "predicted");
    fflush(stderr);
    g_stream_lines++;
    unlock();
}
