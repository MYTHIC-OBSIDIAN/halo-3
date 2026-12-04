// First-boot monitor query. libXrandr and libdrm are optional, as are the window's Wayland libraries.
#define _GNU_SOURCE
#include "display_linux.h"
#include "port_window.h"
#include <dlfcn.h>
#include <fcntl.h>
#include <glob.h>
#include <limits.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <errno.h>
#include <unistd.h>

// Public libXrandr ABI (Xrandr.h). Only the prefixes used by this probe are needed for library-owned objects.
typedef unsigned long xid;
typedef struct {
    xid id;
    unsigned int width, height;
    unsigned long dot_clock;
    unsigned int h_start, h_end, h_total, h_skew, v_start, v_end, v_total;
    char *name;
    unsigned int name_len;
    unsigned long flags;
} rr_mode;
typedef struct {
    unsigned long timestamp, config_timestamp;
    int ncrtc;
    xid *crtcs;
    int noutput;
    xid *outputs;
    int nmode;
    rr_mode *modes;
} rr_resources;
typedef struct {
    unsigned long timestamp;
    xid crtc;
    char *name;
    int name_len;
    unsigned long mm_width, mm_height;
    unsigned short connection, subpixel;
    int ncrtc;
    xid *crtcs;
    int nclone;
    xid *clones;
    int nmode, npreferred;
    xid *modes;
} rr_output;
typedef struct {
    unsigned long timestamp;
    int x, y;
    unsigned int width, height;
    xid mode;
    unsigned short rotation;
} rr_crtc;

// RandR and DRM share the interlace/doublescan timing flags. clock is in Hz.
static unsigned int refresh(double clock, unsigned int htotal, unsigned int vtotal, unsigned long flags)
{
    if (!htotal || !vtotal)
        return 0;
    double hz = clock / htotal / vtotal;
    if (flags & 0x10) hz *= 2; // interlaced
    if (flags & 0x20) hz /= 2; // doublescan
    return hz >= UINT_MAX ? UINT_MAX : (unsigned int)(hz + 0.5);
}

static void randr_modes(linux_output *out, const rr_resources *res, const rr_output *output, const rr_crtc *crtc)
{
    out->rotated = (crtc->rotation & (2 | 8)) != 0; // RR_Rotate_90 / RR_Rotate_270
    out->mode.width = out->rotated ? crtc->height : crtc->width;
    out->mode.height = out->rotated ? crtc->width : crtc->height;
    if (output->name_len > 0 && (size_t)output->name_len < sizeof(out->connector)) {
        memcpy(out->connector, output->name, output->name_len);
        out->connector[output->name_len] = 0;
    }
    for (int i = 0; i < res->nmode; ++i) {
        const rr_mode *mode = &res->modes[i];
        if (mode->width != out->mode.width || mode->height != out->mode.height)
            continue;
        for (int j = 0; j < output->nmode; ++j) {
            if (output->modes[j] == mode->id) {
                unsigned int hz = refresh(mode->dot_clock, mode->h_total, mode->v_total, mode->flags);
                if (hz > out->mode.hz) out->mode.hz = hz;
                break;
            }
        }
    }
}

int port_x11_primary_output(linux_output *out)
{
    const char *display = getenv("DISPLAY");
    if (!display || !*display)
        return 0;
    void *lib = dlopen("libXrandr.so.2", RTLD_NOW | RTLD_LOCAL);
    if (!lib)
        return 0;
    // Xlib functions come from libXrandr's own dependencies.
    void *(*open_display)(const char *) = dlsym(lib, "XOpenDisplay");
    int (*close_display)(void *) = dlsym(lib, "XCloseDisplay");
    xid (*root_window)(void *) = dlsym(lib, "XDefaultRootWindow");
    int (*version)(void *, int *, int *) = dlsym(lib, "XRRQueryVersion");
    xid (*primary)(void *, xid) = dlsym(lib, "XRRGetOutputPrimary");
    rr_resources *(*resources)(void *, xid) = dlsym(lib, "XRRGetScreenResourcesCurrent");
    rr_output *(*output_info)(void *, rr_resources *, xid) = dlsym(lib, "XRRGetOutputInfo");
    rr_crtc *(*crtc_info)(void *, rr_resources *, xid) = dlsym(lib, "XRRGetCrtcInfo");
    void (*free_resources)(rr_resources *) = dlsym(lib, "XRRFreeScreenResources");
    void (*free_output)(rr_output *) = dlsym(lib, "XRRFreeOutputInfo");
    void (*free_crtc)(rr_crtc *) = dlsym(lib, "XRRFreeCrtcInfo");
    if (open_display && close_display && root_window && version && primary && resources && output_info && crtc_info &&
        free_resources && free_output && free_crtc) {
        void *dpy = open_display(display);
        int major, minor;
        if (dpy && version(dpy, &major, &minor) && (major > 1 || (major == 1 && minor >= 3))) {
            xid root = root_window(dpy), selected = primary(dpy, root);
            rr_resources *res = resources(dpy, root);
            for (int i = 0; res && i < res->noutput; ++i) {
                if (selected && selected != res->outputs[i])
                    continue;
                rr_output *output = output_info(dpy, res, res->outputs[i]);
                rr_crtc *crtc = output && !output->connection && output->crtc ? crtc_info(dpy, res, output->crtc) : NULL;
                if (crtc && crtc->mode && (selected || (!crtc->x && !crtc->y)))
                    randr_modes(out, res, output, crtc);
                if (crtc) free_crtc(crtc);
                if (output) free_output(output);
                if (out->mode.width) break;
            }
            if (res) free_resources(res);
        }
        if (dpy) close_display(dpy);
    }
    dlclose(lib);
    return out->mode.width && out->mode.height;
}

// libdrm's drmModeModeInfo and the prefix of drmModeConnector (xf86drmMode.h).
typedef struct {
    uint32_t clock;
    uint16_t width, hstart, hend, htotal, hskew, height, vstart, vend, vtotal, vscan;
    uint32_t vrefresh, flags, type;
    char name[32];
} drm_mode;
typedef struct {
    uint32_t id, encoder, type, type_id, connection, mm_width, mm_height, subpixel;
    int count_modes;
    drm_mode *modes;
} drm_connector;

typedef struct { uint32_t id, type, crtc; } drm_encoder;
typedef struct { uint32_t id, buffer, x, y, width, height; int mode_valid; } drm_crtc;

static void drm_current_size(void *lib, int fd, uint32_t encoder_id, port_display_mode *mode)
{
    drm_encoder *(*get_encoder)(int, uint32_t) = dlsym(lib, "drmModeGetEncoder");
    drm_crtc *(*get_crtc)(int, uint32_t) = dlsym(lib, "drmModeGetCrtc");
    void (*free_encoder)(drm_encoder *) = dlsym(lib, "drmModeFreeEncoder");
    void (*free_crtc)(drm_crtc *) = dlsym(lib, "drmModeFreeCrtc");
    if (!get_encoder || !get_crtc || !free_encoder || !free_crtc)
        return;
    drm_encoder *encoder = get_encoder(fd, encoder_id);
    if (encoder) {
        drm_crtc *crtc = encoder->crtc ? get_crtc(fd, encoder->crtc) : NULL;
        if (crtc) {
            if (crtc->mode_valid && crtc->width && crtc->height) {
                mode->width = crtc->width;
                mode->height = crtc->height;
            }
            free_crtc(crtc);
        }
        free_encoder(encoder);
    }
}

static void drm_modes(linux_output *out, const char *card, unsigned int id, int need_current)
{
    void *lib = dlopen("libdrm.so.2", RTLD_NOW | RTLD_LOCAL);
    if (!lib)
        return;
    drm_connector *(*get)(int, uint32_t) = dlsym(lib, "drmModeGetConnectorCurrent");
    void (*release)(drm_connector *) = dlsym(lib, "drmModeFreeConnector");
    int fd = get && release ? open(card, O_RDONLY | O_CLOEXEC) : -1;
    if (fd >= 0) {
        drm_connector *connector = get(fd, id);
        if (connector) {
            if (need_current && connector->encoder)
                drm_current_size(lib, fd, connector->encoder, &out->mode);
            for (int i = 0; i < connector->count_modes; ++i) {
                const drm_mode *m = &connector->modes[i];
                if (m->width == out->mode.width && m->height == out->mode.height) {
                    double clock = 1000.0 * m->clock / (m->vscan > 1 ? m->vscan : 1);
                    unsigned int hz = refresh(clock, m->htotal, m->vtotal, m->flags);
                    if (!hz) hz = m->vrefresh;
                    if (hz > out->mode.hz) out->mode.hz = hz;
                }
            }
            release(connector);
        }
        close(fd);
    }
    dlclose(lib);
}

static int drm_line(const char *dir, const char *attribute, char *line, size_t size)
{
    char path[PATH_MAX];
    if (snprintf(path, sizeof(path), "%s/%s", dir, attribute) >= (int)sizeof(path))
        return 0;
    FILE *file = fopen(path, "r");
    if (!file) return 0;
    int read = fgets(line, size, file) != NULL;
    fclose(file);
    return read;
}

// wl_output often advertises only the current refresh. Look up all timings on the same kernel connector.
// Without a desktop connector name, a single enabled connector is the only unambiguous fallback.
static void drm_output(linux_output *out)
{
    glob_t entries = {0};
    char line[64];
    const char *selected = NULL;
    if (glob("/sys/class/drm/card*-*", 0, NULL, &entries) == 0) {
        for (size_t i = 0; i < entries.gl_pathc; ++i) {
            const char *dir = entries.gl_pathv[i];
            const char *name = strchr(strrchr(dir, '/') + 1, '-') + 1;
            if (out->connector[0] && strcmp(out->connector, name) != 0)
                continue;
            if (!drm_line(dir, "enabled", line, sizeof(line)) || strcmp(line, "enabled\n") ||
                !drm_line(dir, "status", line, sizeof(line)) || strcmp(line, "connected\n"))
                continue;
            if (selected) { selected = NULL; break; }
            selected = dir;
        }
    }
    if (selected) {
        const int need_current = !out->mode.width;
        if (need_current && drm_line(selected, "modes", line, sizeof(line))) {
            unsigned int w, h;
            if (sscanf(line, "%ux%u", &w, &h) == 2) {
                out->mode.width = w;
                out->mode.height = h;
            }
        }
        unsigned int card, id;
        if (sscanf(strrchr(selected, '/') + 1, "card%u-", &card) == 1 &&
            drm_line(selected, "connector_id", line, sizeof(line)) && sscanf(line, "%u", &id) == 1) {
            char device[32];
            snprintf(device, sizeof(device), "/dev/dri/card%u", card);
            drm_modes(out, device, id, need_current);
        }
    }
    globfree(&entries);
}

void port_config_host_display_mode(port_display_mode *mode)
{
    // A disconnected X server can terminate its client, and a stalled compositor can block a round trip.
    // Query before game threads start, on a separate connection with a bounded lifetime.
    int result[2];
    if (pipe2(result, O_CLOEXEC) != 0) return;
    pid_t pid = fork();
    if (pid == 0) {
        close(result[0]);
        linux_output out = {0};
        int wayland = port_window_system() == PORT_WINDOW_SYSTEM_WAYLAND && port_wayland_primary_output(&out);
        if (wayland || !port_x11_primary_output(&out))
            drm_output(&out);
        if (out.rotated) {
            unsigned int width = out.mode.width;
            out.mode.width = out.mode.height;
            out.mode.height = width;
        }
        ssize_t sent = write(result[1], &out.mode, sizeof(out.mode));
        _exit(sent == sizeof(out.mode) ? 0 : 1);
    }
    close(result[1]);
    if (pid > 0) {
        struct pollfd fd = { result[0], POLLIN, 0 };
        port_display_mode found;
        if (poll(&fd, 1, 2000) > 0 && read(fd.fd, &found, sizeof(found)) == sizeof(found))
            *mode = found;
        else
            kill(pid, SIGKILL);
        while (waitpid(pid, NULL, 0) < 0 && errno == EINTR) {}
    }
    close(result[0]);
}
