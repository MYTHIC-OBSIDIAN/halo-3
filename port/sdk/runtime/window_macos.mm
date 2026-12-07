#import <Cocoa/Cocoa.h>
#import <QuartzCore/CAMetalLayer.h>
#include <pthread.h>
#include "../d3d/gpu_backend.h"
extern "C" {
#include "port_window.h"
#include "port_config.h"
#include "port_runtime.h"
#include "../input/port_input.h"
#include "../xam/clipboard.h"
int PORT_MS_ABI port_game_main(void);
}

static void on_main(dispatch_block_t block)
{
    if ([NSThread isMainThread]) block();
    else dispatch_sync(dispatch_get_main_queue(), block);
}
static pthread_mutex_t input_mutex = PTHREAD_MUTEX_INITIALIZER;
extern "C" void port_window_input_lock(void) { pthread_mutex_lock(&input_mutex); }
extern "C" void port_window_input_unlock(void) { pthread_mutex_unlock(&input_mutex); }

int port_window_key_code(uintptr_t key, intptr_t)
{
    // Hardware key codes for the ANSI keyboard positions, independent of layout.
    static const e_port_key keys[] = {
        k_port_key_a,k_port_key_s,k_port_key_d,k_port_key_f,k_port_key_h,k_port_key_g,k_port_key_z,k_port_key_x,
        k_port_key_c,k_port_key_v,k_port_key_none,k_port_key_b,k_port_key_q,k_port_key_w,k_port_key_e,k_port_key_r,
        k_port_key_y,k_port_key_t,k_port_key_1,k_port_key_2,k_port_key_3,k_port_key_4,k_port_key_6,k_port_key_5,
        k_port_key_equals,k_port_key_9,k_port_key_7,k_port_key_minus,k_port_key_8,k_port_key_0,k_port_key_rbracket,k_port_key_o,
        k_port_key_u,k_port_key_lbracket,k_port_key_i,k_port_key_p,k_port_key_return,k_port_key_l,k_port_key_j,k_port_key_apostrophe,
        k_port_key_k,k_port_key_semicolon,k_port_key_backslash,k_port_key_comma,k_port_key_slash,k_port_key_n,k_port_key_m,k_port_key_period,
        k_port_key_tab,k_port_key_space,k_port_key_grave,k_port_key_backspace,k_port_key_none,k_port_key_escape,
        k_port_key_none,k_port_key_none,k_port_key_lshift,k_port_key_capslock,k_port_key_lalt,k_port_key_lctrl,
        k_port_key_rshift,k_port_key_ralt,k_port_key_rctrl
    };
    if (key < sizeof(keys)/sizeof(*keys)) return keys[key];
    switch (key) {
    case 96: return k_port_key_f5; case 97: return k_port_key_f6; case 98: return k_port_key_f7;
    case 99: return k_port_key_f3; case 100: return k_port_key_f8; case 101: return k_port_key_f9;
    case 103: return k_port_key_f11; case 109: return k_port_key_f10; case 111: return k_port_key_f12;
    case 114: return k_port_key_insert; case 115: return k_port_key_home; case 116: return k_port_key_pageup;
    case 117: return k_port_key_delete; case 118: return k_port_key_f4; case 119: return k_port_key_end;
    case 120: return k_port_key_f2; case 121: return k_port_key_pagedown; case 122: return k_port_key_f1;
    case 123: return k_port_key_left; case 124: return k_port_key_right;
    case 125: return k_port_key_down; case 126: return k_port_key_up;
    default: return k_port_key_none;
    }
}

@interface H3Window : NSWindow <NSWindowDelegate>
@end
static H3Window *window;
static CAMetalLayer *layer;
static pthread_mutex_t geometry_mutex = PTHREAD_MUTEX_INITIALIZER;
static unsigned pixel_width, pixel_height;
static unsigned long revision;
static bool focused = true;
static bool closed;
static bool modifiers[128];

@implementation H3Window
- (void)windowDidResize:(NSNotification *)note
{
    NSRect pixels = [self.contentView convertRectToBacking:self.contentView.bounds];
    layer.contentsScale = self.backingScaleFactor;
    layer.drawableSize = pixels.size;
    pthread_mutex_lock(&geometry_mutex);
    pixel_width = pixels.size.width;
    pixel_height = pixels.size.height;
    ++revision;
    pthread_mutex_unlock(&geometry_mutex);
}
- (void)windowDidChangeBackingProperties:(NSNotification *)note { [self windowDidResize:note]; }
- (void)windowDidBecomeKey:(NSNotification *)note { __atomic_store_n(&focused, true, __ATOMIC_RELEASE); }
- (void)windowWillClose:(NSNotification *)note { __atomic_store_n(&closed, true, __ATOMIC_RELEASE); }
- (void)windowDidResignKey:(NSNotification *)note
{
    port_window_input_lock();
    __atomic_store_n(&focused, false, __ATOMIC_RELEASE);
    memset(modifiers, 0, sizeof(modifiers));
    port_input_release_all();
    port_window_input_unlock();
}
- (void)sendEvent:(NSEvent *)e
{
    port_window_input_lock();
    switch (e.type) {
    case NSEventTypeFlagsChanged: {
        unsigned key = e.keyCode;
        if (key < 128) {
            modifiers[key] = CGEventSourceKeyState(kCGEventSourceStateCombinedSessionState, key);
            port_input_key((e_port_key)port_window_key_code(key,0), modifiers[key]);
        }
        break;
    }
    case NSEventTypeKeyDown: case NSEventTypeKeyUp:
        if (!e.isARepeat) port_input_key((e_port_key)port_window_key_code(e.keyCode,0), e.type == NSEventTypeKeyDown);
        break;
    case NSEventTypeLeftMouseDown: case NSEventTypeLeftMouseUp: case NSEventTypeRightMouseDown:
    case NSEventTypeRightMouseUp: case NSEventTypeOtherMouseDown: case NSEventTypeOtherMouseUp:
        if ((unsigned)e.buttonNumber < k_port_mouse_button_count)
            port_input_mouse_button((e_port_mouse_button)e.buttonNumber, e.type == NSEventTypeLeftMouseDown ||
                e.type == NSEventTypeRightMouseDown || e.type == NSEventTypeOtherMouseDown);
        break;
    case NSEventTypeMouseMoved: case NSEventTypeLeftMouseDragged: case NSEventTypeRightMouseDragged:
    case NSEventTypeOtherMouseDragged: {
        NSRect bounds = self.contentView.bounds;
        NSPoint p = [self.contentView convertPoint:e.locationInWindow fromView:nil];
        port_input_mouse_position(p.x, NSMaxY(bounds)-p.y, bounds.size.width, bounds.size.height);
        if (port_input_mouse_raw()) port_input_mouse_raw_motion(e.deltaX, e.deltaY);
        else port_input_mouse_motion(e.deltaX, e.deltaY);
        break;
    }
    case NSEventTypeScrollWheel: port_input_mouse_wheel((e.scrollingDeltaY > 0) - (e.scrollingDeltaY < 0)); break;
    default: break;
    }
    port_window_input_unlock();
    [super sendEvent:e];
}
@end

int port_window_open(const char *title, unsigned width, unsigned height)
{
    __block int ok = 0;
    on_main(^{
        if (!window) {
            window = [[H3Window alloc] initWithContentRect:NSMakeRect(0,0,width,height)
                styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskResizable|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable
                backing:NSBackingStoreBuffered defer:NO];
            window.releasedWhenClosed = NO;
            window.title = [NSString stringWithUTF8String:title];
            window.acceptsMouseMovedEvents = YES;
            window.delegate = window;
            layer = [CAMetalLayer layer];
            window.contentView.wantsLayer = YES;
            window.contentView.layer = layer;
            [window center];
            [window makeKeyAndOrderFront:nil];
            [window windowDidResize:[NSNotification notificationWithName:NSWindowDidResizeNotification object:window]];
            if (port_config_window_mode() == PORT_WINDOW_MODE_FULLSCREEN) [window toggleFullScreen:nil];
            __atomic_store_n(&closed, false, __ATOMIC_RELEASE);
            port_window_input_lock();
            port_input_keyboard_attach(1);
            port_window_input_unlock();
        }
        ok = window != nil;
    });
    return ok;
}
void port_window_extent(unsigned *w, unsigned *h, unsigned long *rev)
{
    pthread_mutex_lock(&geometry_mutex);
    if (w) *w = pixel_width;
    if (h) *h = pixel_height;
    if (rev) *rev = revision;
    pthread_mutex_unlock(&geometry_mutex);
}
int port_window_system(void) { return PORT_WINDOW_SYSTEM_METAL; }
void *port_window_native_display(void) { return NULL; }
uintptr_t port_window_native_window(void)
{
    __block uintptr_t result; on_main(^{result = (uintptr_t)(__bridge void *)layer;}); return result;
}
int port_window_has_viewporter(void) { return 0; }
int port_window_pump(void) { return !__atomic_load_n(&closed, __ATOMIC_ACQUIRE); }
int port_window_is_focused(void) { return __atomic_load_n(&focused, __ATOMIC_ACQUIRE); }
void port_window_close(void) { on_main(^{ [window close]; window = nil; layer = nil; }); }
extern "C" void port_window_poll_input(void) {} // AppKit delivers events on the main run loop.
extern "C" void port_window_cursor_mode_changed(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{ CGAssociateMouseAndMouseCursorPosition(!port_input_mouse_capture()); });
}
int port_clipboard_host_set(const char *text)
{
    __block int ok = 0;
    on_main(^{ NSString *s = [NSString stringWithUTF8String:text]; if (s) {
        [NSPasteboard.generalPasteboard clearContents]; ok = [NSPasteboard.generalPasteboard setString:s forType:NSPasteboardTypeString];
    }});
    return ok;
}
int port_clipboard_host_get(char *text, unsigned long capacity)
{
    __block int ok = 0;
    on_main(^{ NSString *s = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
        ok = [s getCString:text maxLength:capacity encoding:NSUTF8StringEncoding]; });
    return ok;
}

extern "C" void PORT_MS_ABI port_write_error(const char *s)
{
    size_t left = strlen(s);
    while (left) {
        ssize_t n = write(STDERR_FILENO, s, left);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        s += n; left -= n;
    }
}
extern "C" void PORT_MS_ABI port_exit(int code) { port_input_hardware_shutdown(); _exit(code); }
extern "C" void PORT_MS_ABI port_run_atexit(void) {}
// A dedicated stack keeps game main and its fibers independent of the AppKit run loop.
struct GameArgs { int argc; char **argv; };
static void *game_thread(void *context)
{
    GameArgs args = *static_cast<GameArgs *>(context);
    @autoreleasepool {
        port_install_crash_handler();
        if (args.argc >= 2 && !strcmp(args.argv[1], "--metal-smoke")) {
            NSString *path = args.argc >= 3 ? [NSString stringWithUTF8String:args.argv[2]] :
                [NSBundle.mainBundle pathForResource:@"halo3" ofType:@"metallib"];
            port_exit(port_metal_smoke(path.fileSystemRepresentation ?: "halo3.metallib", args.argc >= 4 ? args.argv[3] : nullptr));
        }
        int result = port_game_main();
        port_exit_flush();
        port_exit(result);
    }
    return nullptr;
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp finishLaunching];
        [NSApp activateIgnoringOtherApps:YES];
        port_config_init();
        port_protect_poisoned_data();
        static GameArgs args = {argc, argv};
        pthread_t thread;
        pthread_attr_t attr;
        pthread_attr_init(&attr);
        pthread_attr_setstacksize(&attr, 8 * 1024 * 1024);
        int failed = pthread_create(&thread, &attr, game_thread, &args);
        pthread_attr_destroy(&attr);
        if (failed) return 1;
        pthread_detach(thread);
        [NSApp run];
    }
    return 0;
}

#include "config_host.h"
void port_config_host_display_mode(port_display_mode *out)
{
    CGDirectDisplayID id = CGMainDisplayID();
    CGDisplayModeRef mode = CGDisplayCopyDisplayMode(id);
    *out = {};
    if (mode) {
        out->width = CGDisplayModeGetPixelWidth(mode);
        out->height = CGDisplayModeGetPixelHeight(mode);
        out->hz = (unsigned)(CGDisplayModeGetRefreshRate(mode) + .5);
        CGDisplayModeRelease(mode);
    }
}
