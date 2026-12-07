#import <GameController/GameController.h>
#import <CoreHaptics/CoreHaptics.h>
extern "C" {
#include "../input/port_input.h"
}

namespace {
struct Motor {
    CHHapticEngine *engine;
    id<CHHapticAdvancedPatternPlayer> player;
};
struct Pad {
    GCController *controller;
    Motor motors[2];
};
Pad pads[PORT_INPUT_USER_COUNT];

void stop(Motor &motor)
{
    [motor.player stopAtTime:CHHapticTimeImmediate error:nil];
    [motor.engine stopWithCompletionHandler:nil];
    motor.player = nil;
    motor.engine = nil;
}

void update_pads()
{
    NSArray *connected = GCController.controllers;
    for (Pad &p : pads) {
        if (p.controller && ![connected containsObject:p.controller]) {
            for (Motor &m : p.motors) stop(m);
            p.controller = nil;
        }
    }
    for (GCController *c in connected) {
        if (!c.extendedGamepad) continue;
        bool known = false;
        for (Pad &p : pads) if (p.controller == c) known = true;
        if (!known) for (Pad &p : pads) if (!p.controller) { p.controller = c; break; }
    }
}

bool vibrate(GCDeviceHaptics *haptics, GCHapticsLocality locality, Motor &motor, unsigned intensity)
{
    if (!intensity) { stop(motor); return true; }
    if (!motor.player) {
        motor.engine = [haptics createEngineWithLocality:locality];
        if (!motor.engine || ![motor.engine startAndReturnError:nil]) return false;
        CHHapticEvent *event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
            parameters:@[] relativeTime:0 duration:1.0];
        CHHapticPattern *pattern = [[CHHapticPattern alloc] initWithEvents:@[event] parameters:@[] error:nil];
        motor.player = [motor.engine createAdvancedPlayerWithPattern:pattern error:nil];
        motor.player.loopEnabled = YES;
        if (![motor.player startAtTime:CHHapticTimeImmediate error:nil]) { stop(motor); return false; }
    }
    CHHapticDynamicParameter *level = [[CHHapticDynamicParameter alloc]
        initWithParameterID:CHHapticDynamicParameterIDHapticIntensityControl value:intensity/65535.f relativeTime:0];
    if ([motor.player sendParameters:@[level] atTime:CHHapticTimeImmediate error:nil]) return true;
    stop(motor);
    return false;
}
}

int port_input_hardware_state(unsigned long user, port_input_gamepad *out, int poll)
{
    (void)poll;
    @autoreleasepool { @synchronized(GCController.class) {
        *out = {};
        update_pads();
        if (user >= PORT_INPUT_USER_COUNT) return 0;
        GCExtendedGamepad *g = pads[user].controller.extendedGamepad;
        if (!g) return 0;
        struct Button { __unsafe_unretained GCControllerButtonInput *button; unsigned mask; };
        const Button map[] = {
            {g.dpad.up,PORT_XINPUT_DPAD_UP}, {g.dpad.down,PORT_XINPUT_DPAD_DOWN},
            {g.dpad.left,PORT_XINPUT_DPAD_LEFT}, {g.dpad.right,PORT_XINPUT_DPAD_RIGHT},
            {g.buttonA,PORT_XINPUT_A}, {g.buttonB,PORT_XINPUT_B}, {g.buttonX,PORT_XINPUT_X}, {g.buttonY,PORT_XINPUT_Y},
            {g.buttonMenu,PORT_XINPUT_START}, {g.buttonOptions,PORT_XINPUT_BACK}, {g.buttonHome,PORT_XINPUT_GUIDE},
            {g.leftShoulder,PORT_XINPUT_LEFT_SHOULDER}, {g.rightShoulder,PORT_XINPUT_RIGHT_SHOULDER},
            {g.leftThumbstickButton,PORT_XINPUT_LEFT_THUMB}, {g.rightThumbstickButton,PORT_XINPUT_RIGHT_THUMB}
        };
        for (const Button &b : map) if (b.button.pressed) out->buttons |= b.mask;
        out->left_trigger = g.leftTrigger.value * 255;
        out->right_trigger = g.rightTrigger.value * 255;
        out->thumb_lx = g.leftThumbstick.xAxis.value * 32767;
        out->thumb_ly = g.leftThumbstick.yAxis.value * 32767;
        out->thumb_rx = g.rightThumbstick.xAxis.value * 32767;
        out->thumb_ry = g.rightThumbstick.yAxis.value * 32767;
        return 1;
    }}
}
int port_input_hardware_vibration(unsigned long user, unsigned short left, unsigned short right)
{
    @autoreleasepool { @synchronized(GCController.class) {
        update_pads();
        if (user >= PORT_INPUT_USER_COUNT) return 0;
        Pad &p = pads[user];
        GCDeviceHaptics *h = p.controller.haptics;
        if (!h) return 0;
        if ([h.supportedLocalities containsObject:GCHapticsLocalityLeftHandle] &&
            [h.supportedLocalities containsObject:GCHapticsLocalityRightHandle]) {
            bool a = vibrate(h, GCHapticsLocalityLeftHandle, p.motors[0], left);
            bool b = vibrate(h, GCHapticsLocalityRightHandle, p.motors[1], right);
            return a && b;
        }
        return vibrate(h, GCHapticsLocalityDefault, p.motors[0], MAX(left,right));
    }}
}
void port_input_hardware_shutdown(void)
{
    @autoreleasepool { @synchronized(GCController.class) {
        for (Pad &p : pads) for (Motor &m : p.motors) stop(m);
    }}
}
