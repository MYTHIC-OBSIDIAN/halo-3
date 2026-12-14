#include "hd_font.h"

// The game can be launched directly, including from network shares on Windows.
static const uint8_t conduit[] = {
#embed "../../data/fonts/halo3.otf"
};
static const uint8_t tvnord[] = {
#embed "../../data/fonts/halo3_tvnord.otf"
};
static const uint8_t rank_numbers[] = {
#embed "../../data/fonts/halo3_rank.ttf"
};

const uint8_t *port_hd_font_data(e_port_hd_font_family family, uint32_t *length)
{
    if (family == PORT_HD_FONT_CONDUIT) {
        *length = sizeof(conduit);
        return conduit;
    }
    if (family == PORT_HD_FONT_TVNORD) {
        *length = sizeof(tvnord);
        return tvnord;
    }
    if (family == PORT_HD_FONT_RANK_NUMBERS) {
        *length = sizeof(rank_numbers);
        return rank_numbers;
    }
    *length = 0;
    return 0;
}
