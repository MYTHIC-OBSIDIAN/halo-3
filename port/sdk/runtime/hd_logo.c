#include "hd_logo.h"

// Embedded, as the HD fonts are (hd_font.c): the game can be launched directly, including from network shares.
static const unsigned char halo3[] = {
#embed "../../data/logos/halo3_logo_ui.png"
};
static const unsigned char bungie[] = {
#embed "../../data/logos/bungielogo.png"
};

PORT_MS_ABI const unsigned char *port_hd_logo_png(int logo, unsigned int *length)
{
    if (logo == PORT_HD_LOGO_HALO3) {
        *length = sizeof(halo3);
        return halo3;
    }
    if (logo == PORT_HD_LOGO_BUNGIE) {
        *length = sizeof(bungie);
        return bungie;
    }
    *length = 0;
    return 0;
}
