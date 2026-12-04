// Physical output before desktop scaling. Keep the panel orientation until DRM timings have been matched.
#ifndef PORT_RUNTIME_DISPLAY_LINUX_H
#define PORT_RUNTIME_DISPLAY_LINUX_H
#include "config_host.h"

typedef struct {
    port_display_mode mode;
    char connector[64];
    int rotated;
} linux_output;

int port_wayland_primary_output(linux_output *out);
int port_x11_primary_output(linux_output *out);

#endif
