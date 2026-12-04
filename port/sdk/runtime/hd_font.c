#include "hd_font.h"

// The game can be launched directly, including from network shares on Windows.
static const uint8_t display[] = {
#embed "../../data/fonts/halo3.otf"
};
static const uint8_t body[] = {
#embed "../../data/fonts/halo3_body.otf"
};

const uint8_t *port_hd_font_data(e_port_hd_font_family family, uint32_t *length)
{
    if (family == PORT_HD_FONT_DISPLAY) {
        *length = sizeof(display);
        return display;
    }
    if (family == PORT_HD_FONT_BODY) {
        *length = sizeof(body);
        return body;
    }
    *length = 0;
    return 0;
}
