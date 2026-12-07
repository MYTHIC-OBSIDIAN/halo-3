#include "platform_android.h"
#include "port_runtime.h"
#include "port_window.h"
#include "../input/port_input.h"

#include <pthread.h>
#include <time.h>

static pthread_mutex_t g_window_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_window_ready = PTHREAD_COND_INITIALIZER;
static pthread_mutex_t g_input_lock = PTHREAD_MUTEX_INITIALIZER;
static ANativeWindow *g_window;
static unsigned long g_revision;
// The presenter owns a second reference from surface creation through vkDestroySurfaceKHR.
static ANativeWindow *g_render_window;
static int g_retiring;
static int g_resumed;
static int g_ended;
static int g_focused;
static long long g_suspended_at;
static long long g_suspended_ticks;

int PORT_MS_ABI QueryPerformanceCounter(long long *count);

int PORT_MS_ABI port_android_frame_counter(long long *count)
{
    pthread_mutex_lock(&g_window_lock);
    QueryPerformanceCounter(count);
    *count = (g_suspended_at ? g_suspended_at : *count) - g_suspended_ticks;
    pthread_mutex_unlock(&g_window_lock);
    return 1;
}

void port_window_input_lock(void) { pthread_mutex_lock(&g_input_lock); }
void port_window_input_unlock(void) { pthread_mutex_unlock(&g_input_lock); }

static void release_input(void)
{
    port_window_input_lock();
    port_input_release_all();
    port_window_input_unlock();
    port_input_hardware_shutdown();
}

static int active(void)
{
    return g_window && g_focused && g_resumed && !g_ended;
}

static void availability_changed(void)
{
    int foreground = active();
    if (!foreground) {
        if (!g_suspended_at) QueryPerformanceCounter(&g_suspended_at);
        if (g_render_window) g_retiring = 1;
    } else if (g_suspended_at) {
        long long now;
        QueryPerformanceCounter(&now);
        g_suspended_ticks += now - g_suspended_at;
        g_suspended_at = 0;
    }
    port_android_audio_set_active(foreground);
    pthread_cond_broadcast(&g_window_ready);
}

void port_android_window_set(ANativeWindow *window)
{
    pthread_mutex_lock(&g_window_lock);
    if (window && !g_ended && g_window != window) {
        ANativeWindow_acquire(window);
        if (g_window) {
            g_retiring = g_render_window != NULL;
            ANativeWindow_release(g_window);
        }
        g_window = window;
        g_revision++;
        availability_changed();
    }
    pthread_mutex_unlock(&g_window_lock);
}

ANativeWindow *port_android_render_window(void)
{
    pthread_mutex_lock(&g_window_lock);
    ANativeWindow *window = active() && !g_retiring ? g_window : NULL;
    if (window && !g_render_window) {
        ANativeWindow_acquire(window);
        g_render_window = window;
    }
    pthread_mutex_unlock(&g_window_lock);
    return window;
}

int port_android_surface_retiring(void)
{
    pthread_mutex_lock(&g_window_lock);
    int retiring = g_retiring;
    pthread_mutex_unlock(&g_window_lock);
    return retiring;
}

void port_android_surface_released(void)
{
    pthread_mutex_lock(&g_window_lock);
    if (g_render_window) ANativeWindow_release(g_render_window);
    g_render_window = NULL;
    g_retiring = 0;
    pthread_cond_broadcast(&g_window_ready);
    pthread_mutex_unlock(&g_window_lock);
}

void port_android_window_terminate(void)
{
    struct timespec deadline;
    clock_gettime(CLOCK_MONOTONIC, &deadline);
    deadline.tv_sec += 2;

    pthread_mutex_lock(&g_window_lock);
    ANativeWindow *old = g_window;
    g_window = NULL;
    g_revision++;
    g_retiring = g_render_window != NULL;
    availability_changed();
    if (g_retiring) {
        pthread_mutex_unlock(&g_window_lock);
        port_android_gpu_request_retirement();
        pthread_mutex_lock(&g_window_lock);
        while (g_retiring) {
            if (pthread_cond_timedwait_monotonic_np(&g_window_ready, &g_window_lock, &deadline) != 0) {
                // A wedged driver cannot block NativeActivity forever. The render reference
                // stays pinned and must be retired before any new surface can be attached.
                port_write_error("port: Android surface retirement timed out\n");
                break;
            }
        }
    }
    if (old) ANativeWindow_release(old);
    pthread_mutex_unlock(&g_window_lock);
}

void port_android_window_resumed(int resumed)
{
    pthread_mutex_lock(&g_window_lock);
    g_resumed = resumed;
    availability_changed();
    pthread_mutex_unlock(&g_window_lock);
    if (!resumed) release_input();
}

void port_android_window_wait(int presenter)
{
    pthread_mutex_lock(&g_window_lock);
    while (!g_ended) {
        if (presenter && g_retiring) {
            pthread_mutex_unlock(&g_window_lock);
            port_android_gpu_retire_surface();
            pthread_mutex_lock(&g_window_lock);
        } else if (active() || (!presenter && g_render_window)) {
            break;
        } else {
            pthread_cond_wait(&g_window_ready, &g_window_lock);
        }
    }
    pthread_mutex_unlock(&g_window_lock);
}

void port_android_window_resize(void)
{
    pthread_mutex_lock(&g_window_lock);
    g_revision++;
    pthread_mutex_unlock(&g_window_lock);
}

void port_android_window_focus(int focused)
{
    pthread_mutex_lock(&g_window_lock);
    g_focused = focused;
    availability_changed();
    pthread_mutex_unlock(&g_window_lock);
    if (!focused) release_input();
}

int port_window_system(void) { return PORT_WINDOW_SYSTEM_ANDROID; }
void *port_window_native_display(void) { return 0; }
int port_window_has_viewporter(void) { return 0; }

int port_window_open(const char *title, unsigned int width, unsigned int height)
{
    (void)title;
    (void)width;
    (void)height;
    pthread_mutex_lock(&g_window_lock);
    while (g_window == 0 && !g_ended)
        pthread_cond_wait(&g_window_ready, &g_window_lock);
    int ok = g_window != 0 && !g_ended;
    pthread_mutex_unlock(&g_window_lock);
    if (!ok)
        return 0;
    port_window_input_lock();
    port_input_keyboard_attach(1);
    port_window_input_unlock();
    return 1;
}

__UINTPTR_TYPE__ port_window_native_window(void)
{
    pthread_mutex_lock(&g_window_lock);
    __UINTPTR_TYPE__ window = (__UINTPTR_TYPE__)g_window;
    pthread_mutex_unlock(&g_window_lock);
    return window;
}

void port_window_extent(unsigned int *width, unsigned int *height, unsigned long *revision)
{
    pthread_mutex_lock(&g_window_lock);
    int w = g_window && !g_ended ? ANativeWindow_getWidth(g_window) : 0;
    int h = g_window && !g_ended ? ANativeWindow_getHeight(g_window) : 0;
    if (width)
        *width = w > 0 ? (unsigned int)w : 0;
    if (height)
        *height = h > 0 ? (unsigned int)h : 0;
    if (revision)
        *revision = g_revision;
    pthread_mutex_unlock(&g_window_lock);
}

int port_window_pump(void)
{
    pthread_mutex_lock(&g_window_lock);
    int live = !g_ended;
    pthread_mutex_unlock(&g_window_lock);
    return live;
}

int port_window_key_code(__UINTPTR_TYPE__ host_key, __INTPTR_TYPE__ host_flags)
{
    (void)host_key;
    (void)host_flags;
    return 0;
}

int port_window_is_focused(void)
{
    pthread_mutex_lock(&g_window_lock);
    int focused = g_focused && !g_ended;
    pthread_mutex_unlock(&g_window_lock);
    return focused;
}

void port_android_window_end(void)
{
    pthread_mutex_lock(&g_window_lock);
    g_ended = 1;
    availability_changed();
    pthread_mutex_unlock(&g_window_lock);
}

void port_window_close(void)
{
    port_android_window_end();
    pthread_mutex_lock(&g_window_lock);
    if (g_window) ANativeWindow_release(g_window);
    g_window = NULL;
    pthread_mutex_unlock(&g_window_lock);
    port_window_input_lock();
    port_input_keyboard_attach(0);
    port_window_input_unlock();
}

// The NativeActivity looper dispatches input independently of the game threads.
void port_window_poll_input(void) {}
void port_window_cursor_mode_changed(void) {}
