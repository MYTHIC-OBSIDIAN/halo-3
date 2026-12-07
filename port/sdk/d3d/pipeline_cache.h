#ifndef PORT_D3D_PIPELINE_CACHE_H
#define PORT_D3D_PIPELINE_CACHE_H

// Included after the host CRT. The on-disk header precedes the driver payload.
struct s_pipeline_cache_header {
    uint32_t magic, version, size, hash;
};
static const uint32_t k_pipeline_cache_magic = 0x43503348u; // H3PC
static const uint32_t k_pipeline_cache_version = 1;

struct s_xe_key_file_header {
    uint32_t magic, version, key_size, pack, count, hash;
};
static const uint32_t k_xe_key_magic = 0x4b503348u; // H3PK
static const uint32_t k_xe_key_version = 2;
static const uint32_t k_xe_key_capacity = 8192;

#ifdef __cplusplus
extern "C" {
#endif
uint32_t gpu_hash_bytes(uint32_t hash, const void *data, size_t size);
#ifdef __cplusplus
}
#endif

static inline uint32_t pipeline_pack_signature(uint32_t version, uint32_t abi, uint32_t modules, uint32_t count,
                                               uint32_t tess_vs, uint32_t tess_tcs, uint32_t crc)
{
    const uint32_t header[] = {version, abi, modules, count, tess_vs, tess_tcs};
    uint32_t hash = gpu_hash_bytes(2166136261u, header, sizeof(header));
    return abi == 6 ? gpu_hash_bytes(hash, &crc, sizeof(crc)) : hash;
}

static inline uint32_t pipeline_shader_signature(uint32_t hash, uint32_t module, uint32_t stage, uint32_t model,
                                                 uint32_t flags, uint32_t outputs, uint32_t inputs,
                                                 uint32_t bytes, const char *name)
{
    const uint32_t mapping[] = {module, stage, model, flags, outputs, inputs, bytes};
    return gpu_hash_bytes(gpu_hash_bytes(hash, mapping, sizeof(mapping)), name, strlen(name) + 1);
}

static inline void vulkan_cache_filename(char name[64], uint32_t abi, uint32_t crc)
{
    if (abi)
        snprintf(name, 64, "pipeline_cache.abi%u.%08x.bin", abi, crc);
    else
        snprintf(name, 64, "pipeline_cache.v2.%08x.bin", crc);
}

static inline void pipeline_seed_filename(char name[64], uint32_t abi, uint32_t crc)
{
    if (!abi)
        snprintf(name, 64, "pipeline_keys.v2.%08x.bin", crc);
    else if (abi == 6)
        snprintf(name, 64, "pipeline_keys.abi6.%08x.bin", crc);
    else
        snprintf(name, 64, "pipeline_keys.bin");
}


#if defined(_WIN32) || (defined(__linux__) && !defined(__ANDROID__))
#ifdef __cplusplus
extern "C" {
#endif
unsigned long port_pipeline_publish(const char *path, const void *data, unsigned long size);
#ifdef __cplusplus
}
#endif
#else
#define port_pipeline_publish port_host_write_file_atomic
#endif

// Completion belongs to one atomic publication of the driver cache. The probe
// checks only file metadata. The renderer still verifies the payload checksum.
#if !defined(__APPLE__)
#ifdef _WIN32
#include "../kernel/win32_host.h"
#ifdef __cplusplus
extern "C" {
#endif
int _fileno(FILE *);
intptr_t _get_osfhandle(int);
struct pipeline_file_info {
    uint32_t attributes, created[2], accessed[2], written[2], volume;
    uint32_t size_high, size_low, links, index_high, index_low;
};
PORT_HOST_IMPORT(int, GetFileInformationByHandle, 8, (void *, struct pipeline_file_info *));
#ifdef __cplusplus
}
#endif
#else
#include <sys/stat.h>
#endif

struct s_pipeline_stamp {
    uint64_t inputs, inode, size;
    int64_t changed_sec, changed_nsec;
};

static inline int pipeline_file_stamp(FILE *file, uint64_t inputs, struct s_pipeline_stamp *out)
{
#ifdef _WIN32
    struct pipeline_file_info st;
    if (!host_GetFileInformationByHandle((void *)_get_osfhandle(_fileno(file)), &st)) return 0;
    out->inode = ((uint64_t)st.index_high << 32) | st.index_low;
    out->size = ((uint64_t)st.size_high << 32) | st.size_low;
    out->changed_sec = ((uint64_t)st.written[1] << 32) | st.written[0];
    out->changed_nsec = st.volume;
#else
    struct stat st;
    if (fstat(fileno(file), &st)) return 0;
    out->inode = st.st_ino;
    out->size = st.st_size;
    out->changed_sec = st.st_ctim.tv_sec;
    out->changed_nsec = st.st_ctim.tv_nsec;
#endif
    out->inputs = inputs;
    return 1;
}

static inline uint64_t read_pipeline_stamp(const char *cache, FILE *file)
{
    char path[4096];
    struct s_pipeline_stamp saved, expected;
    if (strlen(cache) + sizeof(".warm") > sizeof(path)) return 0;
    snprintf(path, sizeof(path), "%s.warm", cache);
    FILE *proof = fopen(path, "rb");
    if (!proof) return 0;
    int valid = fread(&saved, sizeof(saved), 1, proof) == 1;
    fclose(proof);
    return valid && pipeline_file_stamp(file, saved.inputs, &expected) &&
           !memcmp(&saved, &expected, sizeof(saved)) ? saved.inputs : 0;
}
#endif

// Locations shared by the launcher probe and the replay queue. Try the seed
// beside the selected pack first, then the one shipped beside the executable.
static inline int pipeline_seed_path(char *out, size_t capacity, const char *pack,
                                     const char *exe_dir, const char *name, unsigned index)
{
    if (index == 0) {
        if (!pack || !*pack) return 0;
        const char *base = pack;
        for (const char *c = pack; *c; ++c)
            if (*c == '/' || *c == '\\') base = c + 1;
        size_t prefix = (size_t)(base - pack);
        if (prefix + strlen(name) >= capacity) return 0;
        memcpy(out, pack, prefix);
        memcpy(out + prefix, name, strlen(name) + 1);
    } else {
        if (!*exe_dir || strlen(exe_dir) + 1 + strlen(name) >= capacity) return 0;
        snprintf(out, capacity, "%s/%s", exe_dir, name);
    }
    return 1;
}

#endif
