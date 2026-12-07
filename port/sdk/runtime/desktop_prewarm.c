// Desktop launch probe. Read pack and seed metadata before loading Vulkan or
// decompressing any modules. A failed optimization is optional to the launcher.
#if defined(_WIN32) || (defined(__linux__) && !defined(__ANDROID__))
#define _GNU_SOURCE
#include <stdbool.h>
#include "../d3d/gpu_crt.h"
#include "../d3d/gpu_backend.h"
#include "../d3d/vulkan_host.h"
#include "../d3d/vulkan_mini.h"
#include "../d3d/pipeline_cache.h"
#include "../../shaders/shader_pack.h"
#include "../kernel/storage.h"
#include "../kernel/storage_host.h"
#include "port_runtime.h"

int port_gpu_prewarm_pack(const char *, const char *, uint64_t, bool (*)(void *, unsigned, unsigned), void *);
void *port_find_companion(const char *, int, void *(*)(const char *, void *), void *);

// The game and the launcher can save simultaneously. Give each process its
// own staging file, then atomically rename the flushed payload or proof.
#ifdef _WIN32
int _getpid(void);
#else
#include <unistd.h>
#endif

unsigned long port_pipeline_publish(const char *path, const void *data, unsigned long size)
{
    char temporary[PORT_STORAGE_PATH];
#ifdef _WIN32
    int pid = _getpid();
#else
    int pid = getpid();
#endif
    if (strlen(path) + 16 >= sizeof(temporary)) return 31;
    snprintf(temporary, sizeof(temporary), "%s.%d.tmp", path, pid);
    unsigned long error = port_host_write_file_durable(temporary, data, size);
    if (!error) error = port_host_rename_file(temporary, path);
    if (error) port_host_remove_file(temporary);
    return error;
}

static uint64_t mix(uint64_t h, const void *bytes, size_t size)
{
    const unsigned char *p = bytes;
    while (size--) h = (h ^ *p++) * UINT64_C(1099511628211);
    return h;
}

static uint64_t mix_file(uint64_t hash, FILE *file)
{
    struct s_pipeline_stamp st = {0};
    if (file) pipeline_file_stamp(file, 0, &st);
    return mix(hash, &st, sizeof(st));
}

typedef struct {
    char path[PORT_STORAGE_PATH];
    uint32_t abi, crc, microcode;
    int grid;
    uint64_t identity;
} pack_info;

static int inspect_pack(const char *path, int compare_grid, pack_info *out)
{
    if (!path || !*path || strlen(path) >= sizeof(out->path)) return 0;
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    union { struct s_shader_pack_file_header v2; struct s_shader_pack_file_header_v3 v3; } h;
    int ok = fread(&h, sizeof(h), 1, f) && h.v2.magic == SHADER_PACK_MAGIC;
    if (ok && h.v2.version == SHADER_PACK_VERSION) {
        out->abi = 0;
        out->crc = h.v2.table_crc32;
        out->microcode = h.v2.microcode_count;
        out->grid = k_shader_pack_mask_grid_none;
    } else if (ok && h.v3.version == SHADER_PACK_VERSION_XENOS) {
        out->abi = h.v3.abi_version;
        out->crc = h.v3.table_crc32;
        out->microcode = 0;
        out->grid = k_shader_pack_mask_grid_display;
        if (compare_grid) {
            ok = !fseek(f, h.v3.xenos_offset, SEEK_SET);
            for (unsigned i = 0; ok && i < h.v3.xenos_count; ++i) {
                struct s_shader_pack_file_xenos x;
                ok = fread(&x, sizeof(x), 1, f) != 0;
                if (!ok || x.stage != k_shader_pack_stage_pixel) continue;
                if (!(x.flags & k_shader_pack_xenos_guest_grid_masks)) {
                    out->grid = k_shader_pack_mask_grid_none;
                    break;
                }
                if (!(x.flags & k_shader_pack_xenos_display_grid_masks))
                    out->grid = k_shader_pack_mask_grid_texture_camera;
            }
        }
    } else ok = 0;
    if (ok) {
        memcpy(out->path, path, strlen(path) + 1);
        out->identity = mix_file(UINT64_C(14695981039346656037), f);
    }
    fclose(f);
    return ok;
}

static int active_pack(pack_info *pack)
{
    const char *named = getenv("HALO3_SHADER_PACK");
    if (named && *named) return inspect_pack(named, 0, pack);

    // Same automatic preference as the game. An old optional ABI 6 pack
    // yields to a managed pack built with newer guest-grid support.
    char installed[PORT_STORAGE_PATH] = "", managed[PORT_STORAGE_PATH] = "";
    port_storage_data_file("shaders/halo3_shaders.abi6.pack", installed);
    port_storage_data_file("shaders/halo3_shaders.pack", managed);
    const char *abi6[] = {"shaders/halo3_shaders.abi6.pack", installed, "play/halo3_shaders.abi6.pack"};
    pack_info candidate;
    for (unsigned i = 0; i < 3; ++i) {
        if (inspect_pack(abi6[i], 1, &candidate) && candidate.abi == 6 &&
            (!pack->path[0] || candidate.grid > pack->grid)) {
            *pack = candidate;
            if (pack->grid == k_shader_pack_mask_grid_display) return 1;
        }
    }
    if (pack->path[0]) {
        if (inspect_pack(managed, 1, &candidate) && candidate.grid > pack->grid) *pack = candidate;
        return 1;
    }
    const char *fallback[] = {
#ifdef HALO3_64BIT
        "play/halo3_shaders_xenos.pack",
#endif
        "shaders/halo3_shaders.pack", "tmp/shaders-work/halo3_shaders_all.pack",
        "tmp/shaders-work/halo3_shaders.pack", managed};
    for (unsigned i = 0; i < sizeof(fallback)/sizeof(fallback[0]); ++i)
        if (inspect_pack(fallback[i], 0, pack)) return pack->abi != 6;
    return 0;
}

// ABI 5 uses one unversioned seed filename across different map sets. Its
// signature needs only the entry and string tables, never the module blobs.
static bool pack_signature(const pack_info *pack, uint32_t *signature)
{
    if (!pack->abi) { *signature = pack->crc; return true; }
    FILE *f = fopen(pack->path, "rb");
    if (!f) return false;
    struct s_shader_pack_file_header_v3 h;
    bool ok = fread(&h, sizeof(h), 1, f) && h.string_size && h.string_size <= h.file_size &&
        h.string_offset <= h.file_size - h.string_size && h.xenos_offset < h.file_size &&
        h.xenos_count <= (h.file_size - h.xenos_offset) / sizeof(struct s_shader_pack_file_xenos);
    char *strings = ok ? malloc(h.string_size) : NULL;
    ok = strings && !fseek(f, h.string_offset, SEEK_SET) && fread(strings, h.string_size, 1, f) &&
         !strings[h.string_size-1] && !fseek(f, h.xenos_offset, SEEK_SET);
    if (ok) *signature = pipeline_pack_signature(h.version, h.abi_version, h.module_count, h.xenos_count,
                                                  h.tess_vs_module, h.tess_tcs_module, h.table_crc32);
    for (unsigned i = 0; ok && i < h.xenos_count; ++i) {
        struct s_shader_pack_file_xenos x;
        ok = fread(&x, sizeof(x), 1, f) && x.name_offset < h.string_size;
        if (ok) *signature = pipeline_shader_signature(*signature, x.module_index, x.stage, x.model, x.flags,
            x.vs_outputs, x.ps_inputs, x.microcode_size, strings + x.name_offset);
    }
    free(strings);
    fclose(f);
    return ok;
}

static bool matching_seed(const char *path, uint32_t signature, uint32_t key_size, uint64_t *stamp)
{
    FILE *f = fopen(path, "rb");
    if (!f) return false;
    struct s_xe_key_file_header h;
    struct s_pipeline_stamp identity;
    bool ok = fread(&h, sizeof(h), 1, f) && h.magic == k_xe_key_magic && h.pack == signature &&
              (h.version == 1 || h.version == k_xe_key_version) && h.count && h.count <= k_xe_key_capacity &&
              h.key_size == key_size && pipeline_file_stamp(f, 0, &identity) &&
              identity.size == sizeof(h) + (uint64_t)h.count * h.key_size;
    if (ok) *stamp = mix(*stamp, &identity, sizeof(identity));
    fclose(f);
    return ok;
}

static void *inspect_performance(const char *path, void *context)
{
    pack_info *p = context;
    return inspect_pack(path, 0, p) && !p->abi && p->microcode ? p : NULL;
}

static bool print_progress(void *context, unsigned done, unsigned total)
{
    unsigned *last = context;
    if (total && *last != done) {
        char text[80];
        snprintf(text, sizeof(text), "PREWARM %u %u\n", done, total);
        port_write_error(text); // direct fd write, including when redirected to a pipe
        *last = done;
    }
    return true;
}

// Fingerprint the devices visible to the same loader as the game. No logical
// device, shader module or pipeline is needed to identify a warm cache.
static uint64_t query_driver(void (*snapshot)(uint64_t))
{
    void *lib = port_vk_load_library();
    PFN_vkGetInstanceProcAddr proc = (PFN_vkGetInstanceProcAddr)port_vk_get_proc_addr(lib, "vkGetInstanceProcAddr");
    PFN_vkCreateInstance create = proc ? (PFN_vkCreateInstance)proc(NULL, "vkCreateInstance") : NULL;
    VkInstanceCreateInfo info = {0};
    info.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;
    VkInstance instance;
    uint64_t hash = 0;
    if (create && create(&info, NULL, &instance) == VK_SUCCESS) {
        PFN_vkEnumeratePhysicalDevices enumerate = (PFN_vkEnumeratePhysicalDevices)proc(instance, "vkEnumeratePhysicalDevices");
        PFN_vkGetPhysicalDeviceProperties properties = (PFN_vkGetPhysicalDeviceProperties)proc(instance, "vkGetPhysicalDeviceProperties");
        PFN_vkDestroyInstance destroy = (PFN_vkDestroyInstance)proc(instance, "vkDestroyInstance");
        uint32_t count = 0;
        if (enumerate && properties && enumerate(instance, &count, NULL) == VK_SUCCESS && count) {
            VkPhysicalDevice *devices = calloc(count, sizeof(*devices));
            if (devices && enumerate(instance, &count, devices) == VK_SUCCESS) {
                hash = UINT64_C(14695981039346656037);
                for (unsigned i = 0; i < count; ++i) {
                    VkPhysicalDeviceProperties p;
                    properties(devices[i], &p);
                    uint32_t ids[] = {p.vendorID, p.deviceID, p.driverVersion};
                    hash = mix(mix(hash, ids, sizeof(ids)), p.pipelineCacheUUID, sizeof(p.pipelineCacheUUID));
                }
                if (snapshot) snapshot(hash);
            }
            free(devices);
        }
        if (destroy) destroy(instance, NULL);
    }
    port_vk_unload_library(lib);
    return hash;
}

// Some drivers spend longer creating an instance than the launcher can hide.
// Memoize the actual Vulkan identity while adapter discovery and the driver's
// loaded libraries are unchanged. A miss re-queries Vulkan before compiling.
static struct {
    uint64_t identity, fingerprint;
    char libraries[16384]; // packed NUL-terminated absolute paths
} driver_memo;
static char memo_path[PORT_STORAGE_PATH];
static size_t library_bytes;

static int append_library(const char *path)
{
    size_t length = strlen(path) + 1;
    if (length >= sizeof(driver_memo.libraries) - library_bytes) {
        library_bytes = sizeof(driver_memo.libraries);
        return 1;
    }
    memcpy(driver_memo.libraries + library_bytes, path, length);
    library_bytes += length;
    return 0;
}

#ifdef __linux__
#include <glob.h>
#include <link.h>
static int remember_library(struct dl_phdr_info *object, size_t size, void *unused)
{
    (void)size; (void)unused;
    const char *path = object->dlpi_name;
    if (!*path || !strcmp(path, "linux-vdso.so.1")) return 0;
    if (*path != '/') { library_bytes = sizeof(driver_memo.libraries); return 1; }
    return append_library(path);
}

static void snapshot_libraries(void) { dl_iterate_phdr(remember_library, NULL); }

static uint64_t mix_stat(uint64_t hash, const char *path)
{
    struct stat st = {0};
    stat(path, &st);
    uint64_t info[] = {st.st_dev, st.st_ino, st.st_size, st.st_ctim.tv_sec, st.st_ctim.tv_nsec};
    return mix(mix(hash, path, strlen(path)+1), info, sizeof(info));
}

static uint64_t mix_manifests(uint64_t hash, const char *dirs, const char *suffix)
{
    while (dirs && *dirs) {
        size_t n = strcspn(dirs, ":");
        char pattern[PORT_STORAGE_PATH];
        if (snprintf(pattern, sizeof(pattern), "%.*s%s/vulkan/*/*.json", (int)n, dirs, suffix) >= (int)sizeof(pattern)) return 0;
        glob_t files = {0};
        int rc = glob(pattern, 0, NULL, &files);
        for (size_t k = 0; k < files.gl_pathc; ++k) hash = mix_stat(hash, files.gl_pathv[k]);
        globfree(&files);
        if (rc && rc != GLOB_NOMATCH) return 0;
        dirs += n;
        if (*dirs) ++dirs;
    }
    return hash;
}

static uint64_t driver_fingerprint(void)
{
    char boot[36];
    FILE *f = fopen("/proc/sys/kernel/random/boot_id", "rb");
    if (!f) return 0;
    int ok = fread(boot, sizeof(boot), 1, f) == 1;
    fclose(f);
    if (!ok) return 0;
    uint64_t hash = mix(UINT64_C(14695981039346656037), boot, sizeof(boot));
    const char *const fixed[] = {"/dev/dri", "/etc/ld.so.cache", "/sys/class/drm"};
    for (unsigned i = 0; i < sizeof(fixed)/sizeof(fixed[0]); ++i)
        hash = mix_stat(hash, fixed[i]);
    // Driver selection can differ between Steam, the desktop and a terminal.
    extern char **environ;
    for (char **v = environ; *v; ++v) {
        if (!strncmp(*v, "VK_", 3)) {
            hash = mix(hash, *v, strlen(*v)+1);
            if (strstr(*v, "_PATH=") || strstr(*v, "_FILES=") || !strncmp(*v, "VK_ICD_FILENAMES=", sizeof("VK_ICD_FILENAMES=")-1)) {
                // Loader overrides name manifest files or layer directories.
                const char *paths = strchr(*v, '=') + 1;
                while (*paths) {
                    size_t n = strcspn(paths, ":");
                    char path[PORT_STORAGE_PATH];
                    if (n >= sizeof(path)) return 0;
                    memcpy(path, paths, n);
                    path[n] = 0;
                    hash = mix_stat(hash, path);
                    paths += n;
                    if (*paths) ++paths;
                }
            }
        }
        if (!strncmp(*v, "DRI_", 4) || !strncmp(*v, "__NV", 4) || !strncmp(*v, "MESA_", 5) ||
            !strncmp(*v, "LD_", 3)) hash = mix(hash, *v, strlen(*v)+1);
    }
    const char *roots[] = {"/etc:/usr/local/etc:/etc/xdg:/usr/local/share:/usr/share",
        getenv("XDG_CONFIG_DIRS"), getenv("XDG_DATA_DIRS"), getenv("XDG_CONFIG_HOME"), getenv("XDG_DATA_HOME")};
    for (unsigned i = 0; hash && i < sizeof(roots)/sizeof(roots[0]); ++i)
        hash = mix_manifests(hash, roots[i], "");
    if (hash) hash = mix_manifests(hash, getenv("HOME"), "/.config");
    if (hash) hash = mix_manifests(hash, getenv("HOME"), "/.local/share");
    return hash;
}
#else
PORT_HOST_IMPORT(void *, LoadLibraryA, 4, (const char *));
PORT_HOST_IMPORT(void *, GetProcAddress, 8, (void *, const char *));
PORT_HOST_IMPORT(int, FreeLibrary, 4, (void *));
PORT_HOST_IMPORT(unsigned long, GetModuleFileNameA, 12, (void *, char *, unsigned long));
PORT_HOST_IMPORT(void *, CreateToolhelp32Snapshot, 8, (unsigned, unsigned));
PORT_HOST_IMPORT(int, CloseHandle, 4, (void *));
struct module_entry {
    unsigned size, id, process, global_refs, refs;
    void *base;
    unsigned bytes;
    void *handle;
    char name[256], path[260];
};
PORT_HOST_IMPORT(int, Module32First, 8, (void *, struct module_entry *));
PORT_HOST_IMPORT(int, Module32Next, 8, (void *, struct module_entry *));

static void snapshot_libraries(void)
{
    void *snapshot = host_CreateToolhelp32Snapshot(8, 0); // TH32CS_SNAPMODULE
    if (snapshot == (void *)-1) return;
    struct module_entry e = {.size = sizeof(e)};
    for (int more = host_Module32First(snapshot, &e); more; more = host_Module32Next(snapshot, &e))
        if (append_library(e.path)) break;
    host_CloseHandle(snapshot);
}

static uint64_t mix_stat(uint64_t hash, const char *path)
{
    FILE *f = fopen(path, "rb");
    hash = mix_file(hash, f);
    if (f) fclose(f);
    return hash;
}

static uint64_t driver_fingerprint(void)
{
    // PnP republishes the display map on adapter changes. The display class
    // records driver installation, including per-adapter Vulkan manifests.
    void *advapi = host_LoadLibraryA("advapi32.dll");
    if (!advapi) return 0;
    typedef long (__stdcall *open_key)(void *, const char *, unsigned, unsigned, void **);
    typedef long (__stdcall *info_key)(void *, char *, unsigned *, unsigned *, unsigned *, unsigned *,
        unsigned *, unsigned *, unsigned *, unsigned *, unsigned *, uint64_t *);
    typedef long (__stdcall *enum_key)(void *, unsigned, char *, unsigned *, unsigned *, char *, unsigned *, uint64_t *);
    typedef long (__stdcall *close_key)(void *);
    open_key open = (open_key)host_GetProcAddress(advapi, "RegOpenKeyExA");
    info_key info = (info_key)host_GetProcAddress(advapi, "RegQueryInfoKeyA");
    enum_key next = (enum_key)host_GetProcAddress(advapi, "RegEnumKeyExA");
    close_key close = (close_key)host_GetProcAddress(advapi, "RegCloseKey");
    uint64_t hash = UINT64_C(14695981039346656037);
    const char *keys[] = {"HARDWARE\\DEVICEMAP\\VIDEO", "SYSTEM\\CurrentControlSet\\Control\\Class\\{4d36e968-e325-11ce-bfc1-08002be10318}",
                          "SOFTWARE\\Khronos\\Vulkan\\Drivers", "SOFTWARE\\Khronos\\Vulkan\\ImplicitLayers"};
    for (unsigned i = 0; i < sizeof(keys)/sizeof(keys[0]); ++i) {
        void *key;
        if (!open || !next || !info || !close) { hash = 0; break; }
        long rc = open((void *)(intptr_t)(int32_t)0x80000002u, keys[i], 0, 0x20019, &key); // HKLM, KEY_READ
        if (rc == 2 && i >= 2) continue;
        if (rc) { hash = 0; break; }
        uint64_t changed;
        unsigned count;
        rc = info(key, NULL, NULL, NULL, &count, NULL, NULL, NULL, NULL, NULL, NULL, &changed);
        if (!rc) hash = mix(hash, &changed, sizeof(changed));
        for (unsigned j = 0; !rc && j < count; ++j) {
            char name[256];
            unsigned length = sizeof(name);
            rc = next(key, j, name, &length, NULL, NULL, NULL, &changed);
            if (!rc) hash = mix(mix(hash, name, length), &changed, sizeof(changed));
        }
        close(key);
        if (rc) { hash = 0; break; }
    }
    host_FreeLibrary(advapi);
    if (getenv("VK_DRIVER_FILES") || getenv("VK_ICD_FILENAMES") || getenv("VK_ADD_DRIVER_FILES") ||
        getenv("VK_INSTANCE_LAYERS") || getenv("VK_LOADER_DRIVERS_SELECT") || getenv("VK_LOADER_DRIVERS_DISABLE")) return 0;
    return hash;
}
#endif

static uint64_t fingerprint_with_libraries(void)
{
    uint64_t hash = driver_fingerprint();
    if (!hash) return 0;
    for (const char *p = driver_memo.libraries; *p; p += strlen(p)+1)
        hash = mix_stat(hash, p);
    return hash;
}

static void save_driver(uint64_t identity)
{
    memset(&driver_memo, 0, sizeof(driver_memo));
    library_bytes = 0;
    snapshot_libraries();
    if (!library_bytes || library_bytes == sizeof(driver_memo.libraries)) return;
    driver_memo.identity = identity;
    driver_memo.fingerprint = fingerprint_with_libraries();
    if (driver_memo.fingerprint) port_pipeline_publish(memo_path, &driver_memo, sizeof(driver_memo));
}

static uint64_t driver_identity(void)
{
    if (!port_storage_data_file("pipeline_driver.bin", memo_path)) return query_driver(NULL);
    unsigned size = 0;
    if (!port_host_read_file(memo_path, &driver_memo, sizeof(driver_memo), &size) && size == sizeof(driver_memo) &&
        driver_memo.libraries[0] && !driver_memo.libraries[sizeof(driver_memo.libraries)-1] &&
        !driver_memo.libraries[sizeof(driver_memo.libraries)-2] &&
        driver_memo.fingerprint && driver_memo.fingerprint == fingerprint_with_libraries()) return driver_memo.identity;
    return query_driver(save_driver);
}

int port_desktop_prewarm(void)
{
    uint32_t kinds[2];
    const char *vulkan = getenv("HALO3_VULKAN");
    const char *enabled = getenv("HALO3_PIPELINE_PREWARM"), *cache = getenv("HALO3_PIPELINE_CACHE");
    if ((vulkan && strcmp(vulkan, "1")) || (enabled && !strcmp(enabled, "0")) ||
        (cache && !strcmp(cache, "0")) || !gpu_backend_candidates(gpu_renderer_requested(), kinds) || kinds[0] != k_gpu_backend_vulkan) return 0;

    pack_info pack = {0}, companion = {0};
    if (!active_pack(&pack)) return 0;
    char seed[64], menu[80], exe[PORT_STORAGE_PATH] = "", path[PORT_STORAGE_PATH], cache_name[96];
    port_host_executable_directory(exe, sizeof(exe));
    pipeline_seed_filename(seed, pack.abi, pack.crc);
    snprintf(menu, sizeof(menu), "menu_%s", seed);
    // Renderer code changes can change the pipeline built from the same key.
#ifdef _WIN32
    char image[PORT_STORAGE_PATH];
    unsigned length = host_GetModuleFileNameA(NULL, image, sizeof(image));
    FILE *binary = length && length < sizeof(image) ? fopen(image, "rb") : NULL;
#else
    FILE *binary = fopen("/proc/self/exe", "rb");
#endif
    uint64_t stamp = mix_file(pack.identity, binary);
    if (binary) fclose(binary);
    uint32_t signature;
    if (!pack_signature(&pack, &signature)) return 0;
    const uint32_t key_size = pack.abi ? 324 : 776; // wire layouts checked by the compiler
    bool have_seed = false, have_full_seed = false;
    for (unsigned i = 0; i < 4; ++i) {
        const char *name = i < 2 ? seed : menu;
        if (pipeline_seed_path(path, sizeof(path), pack.path, exe, name, i % 2))
            have_seed |= matching_seed(path, signature, key_size, &stamp);
        if (i == 1) have_full_seed = have_seed;
    }
    if (!have_full_seed && pack.abi && pack.abi != 6) {
        const char *legacy[] = {"play/pipeline_keys.bin", "shaders/pipeline_keys.bin", "port/data/pipeline_keys.bin"};
        for (unsigned i = 0; i < sizeof(legacy)/sizeof(legacy[0]); ++i)
            if (matching_seed(legacy[i], signature, key_size, &stamp)) { have_seed = true; break; }
    }
    // User-recorded keys are supplemental when a release seed exists. Saving
    // a new gameplay key must not invalidate that release's completion stamp.
    if (!have_seed && port_storage_data_file(seed, path)) have_seed = matching_seed(path, signature, key_size, &stamp);
    if (!have_seed) return 0;
    vulkan_cache_filename(cache_name, pack.abi, pack.crc);
    if (pack.abi && port_find_companion(pack.path, 1, inspect_performance, &companion)) {
        snprintf(cache_name, sizeof(cache_name), "pipeline_cache.abi%u.%08x.v2.%08x.bin", pack.abi, pack.crc, companion.crc);
        stamp = mix(stamp, &companion.identity, sizeof(companion.identity));
    }
    if (!port_storage_data_file(cache_name, path)) return 1;
    uint64_t driver = driver_identity();
    if (!driver) return 0;
    const char *adapter = getenv("HALO3_VULKAN_DEVICE");
    if (adapter) stamp = mix(stamp, adapter, strlen(adapter)+1);
    stamp = mix(stamp, &driver, sizeof(driver)) | 1;
    FILE *f = fopen(path, "rb");
    if (f) {
        int warm = read_pipeline_stamp(path, f) == stamp;
        fclose(f);
        if (warm) return 0;
    }
    unsigned last = ~0u;
    return port_gpu_prewarm_pack(pack.path, cache_name, stamp, print_progress, &last) ? 0 : 1;
}
#endif
