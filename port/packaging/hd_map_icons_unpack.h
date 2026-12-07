// port/packaging: Unpacks bundled WebP HD map icons into baseline JPEGs in the user data directory.
// Uses static libwebpdecoder + clean-room port_image_encode (d3dx_encode.cpp), requiring zero
// external runtime libraries or DLLs.
#ifndef PORT_PACKAGING_HD_MAP_ICONS_UNPACK_H
#define PORT_PACKAGING_HD_MAP_ICONS_UNPACK_H

#ifdef __cplusplus
extern "C" {
#endif

#ifdef _WIN32
#include <wchar.h>
// Decodes *.webp icons in webp_dir to <dest_dir>/<stem>.jpg when webp_dir/hd_map_icons.sha256
// differs from dest_dir/.bundle.sha256. Returns number of icons converted (>= 0), or < 0 on error.
int port_unpack_hd_map_icons_dir_w(const wchar_t *webp_dir, const wchar_t *dest_dir);
#else
int port_unpack_hd_map_icons_dir(const char *webp_dir, const char *dest_dir);
#endif

#ifdef __cplusplus
}
#endif

#endif
