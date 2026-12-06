#ifndef PORT_HD_LOGO_H
#define PORT_HD_LOGO_H

#include "port_abi.h"

#ifdef __cplusplus
extern "C" {
#endif

// The main menu's HD logos (port/data/logos, made by port/tools/hd-logos/make_logos.py), drawn while HD Text is on
// in place of the menu's own bitmaps (port/probe/extra/hd_assets.cpp); the 2007 menu's and Mythic's (Disc 2's) logos
// differ, and each has its own
enum e_port_hd_logo {
    PORT_HD_LOGO_HALO3,          // ui\halox\main_menu\halo3_logo_ui, the 2007 menu's (512x64: HALO 3)
    PORT_HD_LOGO_HALO3_MYTHIC,   // Mythic's (512x105: HALO 3 and MYTHIC)
    PORT_HD_LOGO_BUNGIE,         // ui\halox\main_menu\bungielogo, the 2007 menu's (123x47)
    PORT_HD_LOGO_BUNGIE_MYTHIC,  // Mythic's (90x34)
    PORT_HD_LOGO_COUNT
};

// The logo's PNG file, or null
PORT_MS_ABI const unsigned char *port_hd_logo_png(int logo, unsigned int *length);

#ifdef __cplusplus
}
#endif

#endif
