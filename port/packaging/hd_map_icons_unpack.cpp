// port/packaging: Unpacks bundled WebP HD map icons into baseline JPEGs (quality 94) in
// <data_dir>/hd_map_icons/ on first launch or after an update.
// Compiled with -fno-exceptions -fno-rtti; uses only libc/Win32 + libwebpdecoder + d3dx_encode.cpp.
#include "hd_map_icons_unpack.h"
#include "../sdk/d3d/d3dx_encode.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <webp/decode.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <dirent.h>
#include <errno.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace {

constexpr size_t k_max_webp_bytes = 16u * 1024u * 1024u;
constexpr uint32_t k_max_icon_dim = 8192u;
constexpr uint32_t k_jpeg_quality = 94u;

bool valid_stem_char(unsigned int c)
{
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
           (c >= '0' && c <= '9') || c == '_' || c == '-';
}

bool decode_webp_to_jpeg(const uint8_t *webp_data, size_t webp_size, uint8_t **out_jpg, uint32_t *out_size)
{
    *out_jpg = nullptr;
    *out_size = 0;
    if (!webp_data || webp_size < 12 || webp_size > k_max_webp_bytes)
        return false;
    int w = 0, h = 0;
    if (!WebPGetInfo(webp_data, webp_size, &w, &h) || w <= 0 || h <= 0 ||
        (uint32_t)w > k_max_icon_dim || (uint32_t)h > k_max_icon_dim)
        return false;
    // WebPDecodeBGRA writes B,G,R,A bytes -> 0xAARRGGBB on little-endian hosts, matching port_image_encode.
    uint8_t *bgra = WebPDecodeBGRA(webp_data, webp_size, &w, &h);
    if (!bgra)
        return false;
    const int ok = port_image_encode(k_port_image_file_jpeg,
                                     reinterpret_cast<const uint32_t *>(bgra),
                                     (uint32_t)w, (uint32_t)h, (uint32_t)w,
                                     3u, k_jpeg_quality, out_jpg, out_size);
    WebPFree(bgra);
    if (!ok || !*out_jpg || *out_size == 0) {
        free(*out_jpg);
        *out_jpg = nullptr;
        *out_size = 0;
        return false;
    }
    return true;
}

#ifdef _WIN32

bool read_small_stamp_w(const wchar_t *path, char *out, size_t cap)
{
    out[0] = '\0';
    FILE *f = _wfopen(path, L"rb");
    if (!f) return false;
    size_t n = fread(out, 1, cap - 1, f);
    fclose(f);
    out[n] = '\0';
    while (n > 0 && (out[n - 1] == '\r' || out[n - 1] == '\n' || out[n - 1] == ' ' || out[n - 1] == '\t'))
        out[--n] = '\0';
    return n > 0;
}

uint8_t *read_file_w(const wchar_t *path, size_t *out_size)
{
    *out_size = 0;
    FILE *f = _wfopen(path, L"rb");
    if (!f) return nullptr;
    if (_fseeki64(f, 0, SEEK_END) != 0) { fclose(f); return nullptr; }
    __int64 len = _ftelli64(f);
    if (len <= 0 || (uint64_t)len > k_max_webp_bytes || _fseeki64(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return nullptr;
    }
    uint8_t *buf = static_cast<uint8_t *>(malloc((size_t)len));
    if (!buf) { fclose(f); return nullptr; }
    size_t got = fread(buf, 1, (size_t)len, f);
    fclose(f);
    if (got != (size_t)len) { free(buf); return nullptr; }
    *out_size = got;
    return buf;
}

bool write_file_atomic_w(const wchar_t *path, const void *data, size_t size)
{
    wchar_t tmp[1024];
    if (_snwprintf(tmp, 1024, L"%ls.tmp", path) < 0 || tmp[1023] != 0)
        return false;
    FILE *f = _wfopen(tmp, L"wb");
    if (!f) return false;
    size_t wrote = fwrite(data, 1, size, f);
    int closed = fclose(f);
    if (wrote != size || closed != 0) {
        DeleteFileW(tmp);
        return false;
    }
    if (!MoveFileExW(tmp, path, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
        DeleteFileW(tmp);
        return false;
    }
    return true;
}

bool has_any_jpg_w(const wchar_t *dir)
{
    wchar_t pat[1024];
    if (_snwprintf(pat, 1024, L"%ls\\*.jpg", dir) < 0) return false;
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW(pat, &fd);
    if (h == INVALID_HANDLE_VALUE) return false;
    FindClose(h);
    return true;
}

#else

bool read_small_stamp(const char *path, char *out, size_t cap)
{
    out[0] = '\0';
    FILE *f = fopen(path, "rb");
    if (!f) return false;
    size_t n = fread(out, 1, cap - 1, f);
    fclose(f);
    out[n] = '\0';
    while (n > 0 && (out[n - 1] == '\r' || out[n - 1] == '\n' || out[n - 1] == ' ' || out[n - 1] == '\t'))
        out[--n] = '\0';
    return n > 0;
}

uint8_t *read_file_posix(const char *path, size_t *out_size)
{
    *out_size = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return nullptr;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return nullptr; }
    long len = ftell(f);
    if (len <= 0 || (size_t)len > k_max_webp_bytes || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return nullptr;
    }
    uint8_t *buf = static_cast<uint8_t *>(malloc((size_t)len));
    if (!buf) { fclose(f); return nullptr; }
    size_t got = fread(buf, 1, (size_t)len, f);
    fclose(f);
    if (got != (size_t)len) { free(buf); return nullptr; }
    *out_size = got;
    return buf;
}

bool write_file_atomic(const char *path, const void *data, size_t size)
{
    char tmp[1024];
    int n = snprintf(tmp, sizeof(tmp), "%s.tmp", path);
    if (n <= 0 || (size_t)n >= sizeof(tmp)) return false;
    FILE *f = fopen(tmp, "wb");
    if (!f) return false;
    size_t wrote = fwrite(data, 1, size, f);
    int closed = fclose(f);
    if (wrote != size || closed != 0) {
        unlink(tmp);
        return false;
    }
    if (rename(tmp, path) != 0) {
        unlink(tmp);
        return false;
    }
    return true;
}

bool has_any_jpg(const char *dir)
{
    DIR *d = opendir(dir);
    if (!d) return false;
    bool found = false;
    while (struct dirent *de = readdir(d)) {
        size_t len = strlen(de->d_name);
        if (len > 4 && strcmp(de->d_name + len - 4, ".jpg") == 0) {
            found = true;
            break;
        }
    }
    closedir(d);
    return found;
}

#endif

} // namespace

#ifdef _WIN32

extern "C" int port_unpack_hd_map_icons_dir_w(const wchar_t *webp_dir, const wchar_t *dest_dir)
{
    if (!webp_dir || !webp_dir[0] || !dest_dir || !dest_dir[0])
        return 0;

    wchar_t src_stamp_path[1024], dst_stamp_path[1024];
    if (_snwprintf(src_stamp_path, 1024, L"%ls\\hd_map_icons.sha256", webp_dir) < 0 ||
        _snwprintf(dst_stamp_path, 1024, L"%ls\\.bundle.sha256", dest_dir) < 0)
        return -1;

    char src_stamp[128], dst_stamp[128];
    if (!read_small_stamp_w(src_stamp_path, src_stamp, sizeof(src_stamp)))
        return 0; // No bundled WebP icons in this package.
    if (read_small_stamp_w(dst_stamp_path, dst_stamp, sizeof(dst_stamp)) &&
        strcmp(src_stamp, dst_stamp) == 0 && has_any_jpg_w(dest_dir))
        return 0;

    if (!CreateDirectoryW(dest_dir, NULL) && GetLastError() != ERROR_ALREADY_EXISTS)
        return -1;

    wchar_t pat[1024];
    if (_snwprintf(pat, 1024, L"%ls\\*.webp", webp_dir) < 0)
        return -1;

    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW(pat, &fd);
    if (h == INVALID_HANDLE_VALUE)
        return 0;

    int converted = 0, failed = 0;
    do {
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
            continue;
        const wchar_t *name = fd.cFileName;
        size_t nlen = wcslen(name);
        if (nlen <= 5 || nlen >= 120 || _wcsicmp(name + nlen - 5, L".webp") != 0)
            continue;
        size_t stem_len = nlen - 5;
        bool ok_stem = stem_len > 0;
        for (size_t i = 0; i < stem_len && ok_stem; ++i)
            ok_stem = valid_stem_char((unsigned int)name[i]);
        if (!ok_stem)
            continue;

        wchar_t src_path[1024], dst_path[1024];
        if (_snwprintf(src_path, 1024, L"%ls\\%ls", webp_dir, name) < 0 ||
            _snwprintf(dst_path, 1024, L"%ls\\%.*ls.jpg", dest_dir, (int)stem_len, name) < 0) {
            failed++;
            continue;
        }
        size_t webp_size = 0;
        uint8_t *webp_data = read_file_w(src_path, &webp_size);
        if (!webp_data) { failed++; continue; }
        uint8_t *jpg_data = nullptr;
        uint32_t jpg_size = 0;
        bool ok = decode_webp_to_jpeg(webp_data, webp_size, &jpg_data, &jpg_size);
        free(webp_data);
        if (!ok) { failed++; continue; }
        bool wrote = write_file_atomic_w(dst_path, jpg_data, jpg_size);
        free(jpg_data);
        if (wrote) converted++;
        else failed++;
    } while (FindNextFileW(h, &fd));
    FindClose(h);

    if (converted > 0 && failed == 0) {
        char line[132];
        int n = snprintf(line, sizeof(line), "%s\n", src_stamp);
        if (n > 0)
            write_file_atomic_w(dst_stamp_path, line, (size_t)n);
    }
    return failed == 0 ? converted : -1;
}

#else

extern "C" int port_unpack_hd_map_icons_dir(const char *webp_dir, const char *dest_dir)
{
    if (!webp_dir || !webp_dir[0] || !dest_dir || !dest_dir[0])
        return 0;

    char src_stamp_path[1024], dst_stamp_path[1024];
    int n1 = snprintf(src_stamp_path, sizeof(src_stamp_path), "%s/hd_map_icons.sha256", webp_dir);
    int n2 = snprintf(dst_stamp_path, sizeof(dst_stamp_path), "%s/.bundle.sha256", dest_dir);
    if (n1 <= 0 || (size_t)n1 >= sizeof(src_stamp_path) || n2 <= 0 || (size_t)n2 >= sizeof(dst_stamp_path))
        return -1;

    char src_stamp[128], dst_stamp[128];
    if (!read_small_stamp(src_stamp_path, src_stamp, sizeof(src_stamp)))
        return 0; // No bundled WebP icons in this package.
    if (read_small_stamp(dst_stamp_path, dst_stamp, sizeof(dst_stamp)) &&
        strcmp(src_stamp, dst_stamp) == 0 && has_any_jpg(dest_dir))
        return 0;

    if (mkdir(dest_dir, 0755) != 0 && errno != EEXIST)
        return -1;

    DIR *d = opendir(webp_dir);
    if (!d)
        return 0;

    int converted = 0, failed = 0;
    while (struct dirent *de = readdir(d)) {
        const char *name = de->d_name;
        size_t nlen = strlen(name);
        if (nlen <= 5 || nlen >= 120 || strcmp(name + nlen - 5, ".webp") != 0)
            continue;
        size_t stem_len = nlen - 5;
        bool ok_stem = stem_len > 0;
        for (size_t i = 0; i < stem_len && ok_stem; ++i)
            ok_stem = valid_stem_char((unsigned char)name[i]);
        if (!ok_stem)
            continue;

        char src_path[1024], dst_path[1024];
        int s1 = snprintf(src_path, sizeof(src_path), "%s/%s", webp_dir, name);
        int s2 = snprintf(dst_path, sizeof(dst_path), "%s/%.*s.jpg", dest_dir, (int)stem_len, name);
        if (s1 <= 0 || (size_t)s1 >= sizeof(src_path) || s2 <= 0 || (size_t)s2 >= sizeof(dst_path)) {
            failed++;
            continue;
        }
        size_t webp_size = 0;
        uint8_t *webp_data = read_file_posix(src_path, &webp_size);
        if (!webp_data) { failed++; continue; }
        uint8_t *jpg_data = nullptr;
        uint32_t jpg_size = 0;
        bool ok = decode_webp_to_jpeg(webp_data, webp_size, &jpg_data, &jpg_size);
        free(webp_data);
        if (!ok) { failed++; continue; }
        bool wrote = write_file_atomic(dst_path, jpg_data, jpg_size);
        free(jpg_data);
        if (wrote) converted++;
        else failed++;
    }
    closedir(d);

    if (converted > 0 && failed == 0) {
        char line[132];
        int n = snprintf(line, sizeof(line), "%s\n", src_stamp);
        if (n > 0)
            write_file_atomic(dst_stamp_path, line, (size_t)n);
    }
    return failed == 0 ? converted : -1;
}

#endif
