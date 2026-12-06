#include "hd_logo.h"

// Embedded, as the HD fonts are (hd_font.c): the game can be launched directly, including from network shares.
static const unsigned char halo3[] = {
#embed "../../data/logos/halo3_logo_ui.png"
};
static const unsigned char halo3_mythic[] = {
#embed "../../data/logos/halo3_logo_ui_mythic.png"
};
static const unsigned char bungie[] = {
#embed "../../data/logos/bungielogo.png"
};
static const unsigned char bungie_mythic[] = {
#embed "../../data/logos/bungielogo_mythic.png"
};

PORT_MS_ABI const unsigned char *port_hd_logo_png(int logo, unsigned int *length)
{
    switch (logo) {
    case PORT_HD_LOGO_HALO3: *length = sizeof(halo3); return halo3;
    case PORT_HD_LOGO_HALO3_MYTHIC: *length = sizeof(halo3_mythic); return halo3_mythic;
    case PORT_HD_LOGO_BUNGIE: *length = sizeof(bungie); return bungie;
    case PORT_HD_LOGO_BUNGIE_MYTHIC: *length = sizeof(bungie_mythic); return bungie_mythic;
    }
    *length = 0;
    return 0;
}
