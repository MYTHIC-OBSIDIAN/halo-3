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
//
// HD Text (Settings > Graphics) draws the main menu's two logos the same way: ui\halox\main_menu\halo3_logo_ui and
// ui\halox\main_menu\bungielogo (the 2007 menu's or Mythic's, told apart by the bitmap's size), from PNGs built
// into the game (port/data/logos, runtime/hd_logo.c), each made a texture the first time it is asked for:
// gamma-encoded RGB as the menu's own (GPUSIGN_GAMMA), with a box-filtered mip chain down to the packed mip tail (the
// PNGs are stretched to power-of-two sides, as the Xenos lays out mips
// from those). The setting is read once a frame, so it applies live.

#include <xtl.h>
#include <xgraphics.h>
#include <stdlib.h>
#include <string.h>
#include "cache/cache_file_header.h"
#include "runtime/port_config.h"
#include "runtime/hd_logo.h"
#include "d3d/d3dx_decode.h"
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
    signed char *logo_slots;       // by absolute tag index: the HD logo (e_port_hd_logo), or -1
    long frame;
    bool enabled;
    bool logos_enabled;            // HD Text
    D3DTexture *logo_textures;     // the logos' texture headers, below 4 GB
    bool logo_made[PORT_HD_LOGO_COUNT], logo_failed[PORT_HD_LOGO_COUNT];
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

// The HD logo named `name` (its 2007 menu version), or -1
signed char logo_named(const char *name)
{
    if (strcmp(name, "ui\\halox\\main_menu\\halo3_logo_ui") == 0) return PORT_HD_LOGO_HALO3;
    if (strcmp(name, "ui\\halox\\main_menu\\bungielogo") == 0) return PORT_HD_LOGO_BUNGIE;
    return -1;
}

// The version of logo `logo` for a bitmap this size: Mythic's (Disc 2's menu) logos are 512x105 (MYTHIC under HALO 3)
// and 90x34, the 2007 menu's 512x64 and 123x47; drawn over the bitmap's own rectangle, the other's would be stretched
int logo_version(int logo, long width, long height)
{
    if (logo == PORT_HD_LOGO_HALO3 && height * 512 > width * 80)
        return PORT_HD_LOGO_HALO3_MYTHIC;           // taller than 512x80: Mythic's two lines
    if (logo == PORT_HD_LOGO_BUNGIE && width < 110)
        return PORT_HD_LOGO_BUNGIE_MYTHIC;
    return logo;
}

// Notes, for the map `header` belongs to, which of its tags the pack has textures for (and which are the HD logos):
// from the tag name table of its
// cache file (d:\maps\<name>.map; big-endian, as the 360 wrote it)
void read_map_names(const s_cache_file_header *header)
{
    free(g_hd.slots);
    free(g_hd.logo_slots);
    g_hd.slots = 0;
    g_hd.logo_slots = 0;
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
    signed char *logo_slots = (signed char *)malloc(count);
    if (indices && names && slots && logo_slots && port_host_read_at(file, indices_offset, indices, count * 4) == 0 &&
        port_host_read_at(file, buffer_offset, names, buffer_size) == 0) {
        names[buffer_size] = 0;
        for (unsigned long i = 0; i < count; i++) {
            const unsigned long o = load_be32(indices + i * 4);
            slots[i] = o < buffer_size ? entry_named(names + o) : -1;
            logo_slots[i] = o < buffer_size ? logo_named(names + o) : -1;
        }
        g_hd.slots = slots;
        g_hd.logo_slots = logo_slots;
        g_hd.tag_count = (long)count;
        slots = 0;
        logo_slots = 0;
    }
    free(indices);
    free(names);
    free(slots);
    free(logo_slots);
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

// The HD logo's texture: its PNG decoded, as tiled big-endian A8R8G8B8 with gamma-encoded RGB (the menu's own logos are DXT5 with
// GPUSIGN_GAMMA RGB) and a mip chain made by averaging (alpha-weighted, so no dark fringe), down to the level before the
// packed mip tail
D3DTexture *make_logo_texture(int logo)
{
    g_hd.logo_failed[logo] = true;
    if (!g_hd.logo_textures) {
        g_hd.logo_textures = (D3DTexture *)XPhysicalAlloc((PORT_HD_LOGO_COUNT * sizeof(D3DTexture) + 4095) & ~4095ul,
                                                          ~(ULONG_PTR)0, 4096, PAGE_READWRITE);
        if (!g_hd.logo_textures) return 0;
        memset(g_hd.logo_textures, 0, PORT_HD_LOGO_COUNT * sizeof(D3DTexture));
    }
    unsigned int png_size = 0;
    const unsigned char *png = port_hd_logo_png(logo, &png_size);
    s_port_image_info info = {};
    uint32_t *pixels = 0;
    if (!png || !port_image_decode(png, png_size, &info, &pixels) || !pixels)
        return 0;
    const unsigned int width = info.width, height = info.height;
    const unsigned int levels = XGGetMipTailBaseLevel(width, height, FALSE);
    // power-of-two sides (port/tools/hd-logos stretches them so): the Xenos lays mips out from those
    if (width < 32 || height < 32 || width > 4096 || height > 4096 || (width & (width - 1)) != 0 ||
        (height & (height - 1)) != 0 || levels < 1) {
        free(pixels);
        return 0;
    }
    const D3DFORMAT format = (D3DFORMAT)(D3DFMT_A8R8G8B8 | (GPUSIGN_GAMMA << D3DFORMAT_SIGNX_SHIFT) |
                                         (GPUSIGN_GAMMA << D3DFORMAT_SIGNY_SHIFT) |
                                         (GPUSIGN_GAMMA << D3DFORMAT_SIGNZ_SHIFT));
    D3DTexture *texture = &g_hd.logo_textures[logo];
    UINT base_size = 0, mip_size = 0;
    XGSetTextureHeaderEx(width, height, levels, 0, format, 0, 0, 0, 0, 0, texture, &base_size, &mip_size);
    void *base = XPhysicalAlloc((base_size + 4095) & ~4095ul, ~(ULONG_PTR)0, 4096, PAGE_READWRITE);
    void *mips = levels > 1 ? XPhysicalAlloc((mip_size + 4095) & ~4095ul, ~(ULONG_PTR)0, 4096, PAGE_READWRITE) : 0;
    if (!base || (levels > 1 && !mips)) {
        if (base) XPhysicalFree(base);
        if (mips) XPhysicalFree(mips);
        free(pixels);
        return 0;
    }
    memset(base, 0, base_size);
    if (mips) memset(mips, 0, mip_size);
    XGOffsetBaseTextureAddress(texture, base, mips);
    // each level from the one before it (premultiplied, 2x2 averages; an odd last row or column is dropped)
    uint32_t *level = pixels;
    unsigned int w = width, h = height;
    for (unsigned int l = 0; l < levels; l++) {
        if (l > 0) {
            const unsigned int nw = w > 1 ? w / 2 : 1, nh = h > 1 ? h / 2 : 1;
            uint32_t *next = (uint32_t *)malloc((size_t)nw * nh * sizeof(uint32_t));
            if (!next) break;
            for (unsigned int y = 0; y < nh; y++)
                for (unsigned int x = 0; x < nw; x++) {
                    unsigned int sum[4] = { 0, 0, 0, 0 };
                    for (unsigned int k = 0; k < 4; k++) {
                        const unsigned int sx = x * 2 + (k & 1) < w ? x * 2 + (k & 1) : w - 1;
                        const unsigned int sy = y * 2 + (k >> 1) < h ? y * 2 + (k >> 1) : h - 1;
                        const uint32_t p = level[sy * w + sx];
                        const unsigned int a = p >> 24;
                        sum[0] += a;
                        sum[1] += ((p >> 16) & 0xffu) * a;
                        sum[2] += ((p >> 8) & 0xffu) * a;
                        sum[3] += (p & 0xffu) * a;
                    }
                    uint32_t out = 0;
                    if (sum[0] != 0) {
                        out = (((sum[0] + 2) / 4) << 24) | (((sum[1] + sum[0] / 2) / sum[0]) << 16) |
                              (((sum[2] + sum[0] / 2) / sum[0]) << 8) | ((sum[3] + sum[0] / 2) / sum[0]);
                    }
                    next[y * nw + x] = out;
                }
            if (level != pixels) free(level);
            level = next;
            w = nw;
            h = nh;
        }
        XGTEXTURE_DESC desc;
        XGGetTextureDesc(texture, l, &desc);
        uint32_t *destination = (uint32_t *)((char *)(l == 0 ? base : mips) + XGGetMipLevelOffset(texture, 0, l));
        const unsigned int pitch = desc.RowPitch / sizeof(uint32_t);
        // in the console's byte order (the format's 8-in-32 endian swap), as the game's own textures are
        for (unsigned int y = 0; y < h; y++)
            for (unsigned int x = 0; x < w; x++)
                destination[XGAddress2DTiledOffset(x, y, pitch, sizeof(uint32_t))] = __builtin_bswap32(level[y * w + x]);
    }
    if (level != pixels) free(level);
    free(pixels);
    g_hd.logo_failed[logo] = false;
    g_hd.logo_made[logo] = true;
    return texture;
}

} // namespace

// The pack's texture for bitmap `bitmap_index` of bitmap tag `tag_index` when HD Assets is on, or null: the game's own
extern "C" D3DBaseTexture *port_hd_assets_texture(long tag_index, long bitmap_index, const s_cache_file_header *header,
                                                  long frame, long width, long height)
{
    if (bitmap_index != 0 || tag_index == -1 || !header)
        return 0;
    if (g_hd.frame != frame || !g_hd.opened) {
        // once a frame; a stale answer for a frame changes nothing that matters
        g_hd.enabled = port_config_hd_assets() != 0;
        g_hd.logos_enabled = port_config_hd_text() != 0;
        g_hd.frame = frame;
    }
    const bool pack = g_hd.enabled && !(g_hd.opened && !g_hd.available);
    if (!pack && !g_hd.logos_enabled)
        return 0;
    D3DBaseTexture *result = 0;
    lock();
    if (pack && !g_hd.opened)
        open_pack();
    if ((pack && g_hd.available) || g_hd.logos_enabled) {
        if (g_hd.map_header != header || g_hd.map_checksum != header->checksum ||
            strncmp(g_hd.map_name, header->name, sizeof(g_hd.map_name) - 1) != 0)
            read_map_names(header);
        const long absolute = tag_index & 0xffff;
        const int named = g_hd.logos_enabled && absolute < g_hd.tag_count ? g_hd.logo_slots[absolute] : -1;
        const int logo = named >= 0 ? logo_version(named, width, height) : -1;
        if (logo >= 0) {
            result = g_hd.logo_made[logo] ? &g_hd.logo_textures[logo]
                   : g_hd.logo_failed[logo] ? 0 : make_logo_texture(logo);
        } else if (pack && g_hd.available) {
            const short slot = absolute < g_hd.tag_count ? g_hd.slots[absolute] : (short)-1;
            if (slot >= 0) {
                s_pack_entry &entry = g_hd.entries[slot];
                result = entry.texture ? entry.texture : entry.failed ? 0 : make_texture(entry);
            }
        }
    }
    unlock();
    return result;
}
