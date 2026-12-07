#include "platform_android.h"
#include "port_window.h"
#include "../input/port_input.h"

#include <android/keycodes.h>
#include <pthread.h>
#include <time.h>

static pthread_mutex_t g_pad_lock = PTHREAD_MUTEX_INITIALIZER;

typedef struct {
    int connected;
    int32_t device;
    unsigned short keys, hat, taps;
    int left_trigger_key, right_trigger_key;
    unsigned char left_trigger, right_trigger;
    unsigned long long last_poll;
    port_input_gamepad state;
} port_android_pad;

static port_android_pad g_pads[PORT_INPUT_USER_COUNT];

static port_android_pad *lookup_pad(int32_t device)
{
    port_android_pad *free_pad = 0;
    for (unsigned i = 0; i < PORT_INPUT_USER_COUNT; i++) {
        port_android_pad *pad = &g_pads[i];
        if (pad->connected && pad->device == device)
            return pad;
        if (!pad->connected && !free_pad)
            free_pad = pad;
    }
    if (free_pad) {
        free_pad->connected = 1;
        free_pad->device = device;
    }
    return free_pad;
}

static unsigned short button_bit(int32_t key)
{
    switch (key) {
    case AKEYCODE_BUTTON_A: return PORT_XINPUT_A;
    case AKEYCODE_BUTTON_B: return PORT_XINPUT_B;
    case AKEYCODE_BUTTON_X: return PORT_XINPUT_X;
    case AKEYCODE_BUTTON_Y: return PORT_XINPUT_Y;
    case AKEYCODE_BUTTON_L1: return PORT_XINPUT_LEFT_SHOULDER;
    case AKEYCODE_BUTTON_R1: return PORT_XINPUT_RIGHT_SHOULDER;
    case AKEYCODE_BUTTON_THUMBL: return PORT_XINPUT_LEFT_THUMB;
    case AKEYCODE_BUTTON_THUMBR: return PORT_XINPUT_RIGHT_THUMB;
    case AKEYCODE_BUTTON_START: return PORT_XINPUT_START;
    case AKEYCODE_BUTTON_SELECT: return PORT_XINPUT_BACK;
    case AKEYCODE_BUTTON_MODE: return PORT_XINPUT_GUIDE;
    case AKEYCODE_DPAD_UP: return PORT_XINPUT_DPAD_UP;
    case AKEYCODE_DPAD_DOWN: return PORT_XINPUT_DPAD_DOWN;
    case AKEYCODE_DPAD_LEFT: return PORT_XINPUT_DPAD_LEFT;
    case AKEYCODE_DPAD_RIGHT: return PORT_XINPUT_DPAD_RIGHT;
    default: return 0;
    }
}

static short stick(float v)
{
    if (v != v) return 0;
    if (v >= 1.0f) return 32767;
    if (v <= -1.0f) return -32768;
    return (short)(v * 32767.0f);
}

static unsigned char trigger(float v)
{
    if (v >= 1.0f) return 255;
    if (!(v > 0.0f)) return 0;
    return (unsigned char)(v * 255.0f);
}

static int gamepad_event(AInputEvent *event, int type)
{
    int32_t key = type == AINPUT_EVENT_TYPE_KEY ? AKeyEvent_getKeyCode(event) : AKEYCODE_UNKNOWN;
    unsigned short bit = button_bit(key);
    if (type == AINPUT_EVENT_TYPE_KEY && !bit && key != AKEYCODE_BUTTON_L2 && key != AKEYCODE_BUTTON_R2)
        return 0;
    pthread_mutex_lock(&g_pad_lock);
    port_android_pad *pad = lookup_pad(AInputEvent_getDeviceId(event));
    if (pad) {
        const unsigned short before = pad->state.buttons;
        if (type == AINPUT_EVENT_TYPE_KEY) {
            const int down = AKeyEvent_getAction(event) == AKEY_EVENT_ACTION_DOWN;
            pad->keys = down ? pad->keys | bit : pad->keys & ~bit;
            if (key == AKEYCODE_BUTTON_L2) pad->left_trigger_key = down;
            if (key == AKEYCODE_BUTTON_R2) pad->right_trigger_key = down;
        } else {
            float x = AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_HAT_X, 0);
            float y = AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_HAT_Y, 0);
            pad->hat = (x < -0.5f ? PORT_XINPUT_DPAD_LEFT : x > 0.5f ? PORT_XINPUT_DPAD_RIGHT : 0) |
                       (y < -0.5f ? PORT_XINPUT_DPAD_UP : y > 0.5f ? PORT_XINPUT_DPAD_DOWN : 0);
            pad->state.thumb_lx = stick(AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_X, 0));
            pad->state.thumb_ly = stick(-AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_Y, 0));
            pad->state.thumb_rx = stick(AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_Z, 0));
            pad->state.thumb_ry = stick(-AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_RZ, 0));
            pad->left_trigger = trigger(AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_LTRIGGER, 0));
            pad->right_trigger = trigger(AMotionEvent_getAxisValue(event, AMOTION_EVENT_AXIS_RTRIGGER, 0));
        }
        pad->state.buttons = pad->keys | pad->hat;
        pad->state.left_trigger = pad->left_trigger_key ? 255 : pad->left_trigger;
        pad->state.right_trigger = pad->right_trigger_key ? 255 : pad->right_trigger;
        pad->taps |= pad->state.buttons & ~before;
    }
    pthread_mutex_unlock(&g_pad_lock);
    return pad != 0;
}

int32_t port_android_input(AInputEvent *event)
{
    const int type = AInputEvent_getType(event);
    const int32_t source = AInputEvent_getSource(event);
    if ((type == AINPUT_EVENT_TYPE_KEY && ((source & AINPUT_SOURCE_GAMEPAD) == AINPUT_SOURCE_GAMEPAD ||
                                         (source & AINPUT_SOURCE_DPAD) == AINPUT_SOURCE_DPAD)) ||
        (type == AINPUT_EVENT_TYPE_MOTION && (source & AINPUT_SOURCE_JOYSTICK) == AINPUT_SOURCE_JOYSTICK))
        return gamepad_event(event, type);
    if (type != AINPUT_EVENT_TYPE_MOTION || (source & AINPUT_SOURCE_TOUCHSCREEN) != AINPUT_SOURCE_TOUCHSCREEN)
        return 0;
    const int action = AMotionEvent_getAction(event) & AMOTION_EVENT_ACTION_MASK;
    if (action == AMOTION_EVENT_ACTION_CANCEL || action == AMOTION_EVENT_ACTION_UP) {
        port_window_input_lock();
        port_input_mouse_button(k_port_mouse_left, 0);
        port_window_input_unlock();
        return 1;
    }
    if (port_input_mouse_capture() || (action != AMOTION_EVENT_ACTION_MOVE && action != AMOTION_EVENT_ACTION_DOWN))
        return 0;
    unsigned int width, height;
    port_window_extent(&width, &height, 0);
    if (!width || !height)
        return 0;
    port_window_input_lock();
    port_input_mouse_position((int)AMotionEvent_getX(event, 0), (int)AMotionEvent_getY(event, 0), (int)width, (int)height);
    if (action == AMOTION_EVENT_ACTION_DOWN)
        port_input_mouse_button(k_port_mouse_left, 1);
    port_window_input_unlock();
    return 1;
}

int port_input_hardware_state(unsigned long user, port_input_gamepad *out, int poll)
{
    if (user >= PORT_INPUT_USER_COUNT)
        return 0;
    pthread_mutex_lock(&g_pad_lock);
    port_android_pad *pad = &g_pads[user];
    *out = pad->state;
    if (poll && pad->connected) {
        struct timespec now;
        clock_gettime(CLOCK_MONOTONIC, &now);
        unsigned long long ms = (unsigned long long)now.tv_sec * 1000 + now.tv_nsec / 1000000;
        if (ms - pad->last_poll <= PORT_INPUT_TAP_WINDOW_MS)
            out->buttons |= pad->taps;
        pad->last_poll = ms;
        pad->taps = 0;
    }
    int connected = pad->connected;
    pthread_mutex_unlock(&g_pad_lock);
    return connected;
}

int port_input_hardware_vibration(unsigned long user, unsigned short left, unsigned short right)
{
    (void)left;
    (void)right;
    port_input_gamepad state;
    return port_input_hardware_state(user, &state, 0);
}

void port_input_hardware_shutdown(void)
{
    pthread_mutex_lock(&g_pad_lock);
    for (unsigned i = 0; i < PORT_INPUT_USER_COUNT; i++)
        g_pads[i] = (port_android_pad){0};
    pthread_mutex_unlock(&g_pad_lock);
}
