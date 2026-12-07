// port/sdk/input (both hosts): shared rumble coalescing, deadband, and rate-limiting state per controller.
//
// Halo 3 recalculates motor speeds every render frame (60-240+ FPS) from smooth floating-point curves. Sending every
// 1-unit change (out of 65535) synchronously to 4 controllers floods USB and especially Bluetooth HID output queues,
// causing multi-second lag, dropped/stuck stops, and transient kernel errors.
//
// Policy:
//   - OFF -> ON and ON -> OFF transitions send immediately (0 ms delay) so impacts and stops stay crisp.
//   - Continuous modulation (ON -> ON) is coalesced to at most once every PORT_RUMBLE_MIN_INTERVAL_MS (50 ms = 20 Hz,
//     faster than physical ERM motor spin-up) and ignores deltas smaller than PORT_RUMBLE_DEADBAND (~2.3% of full
//     scale), except when an individual motor transitions between 0 and non-zero.
//   - Transient send failures back off by PORT_RUMBLE_RETRY_MS (50 ms) and retry automatically without dropping the
//     latest target (including a pending stop).
#ifndef PORT_INPUT_RUMBLE_FILTER_H
#define PORT_INPUT_RUMBLE_FILTER_H

#define PORT_RUMBLE_MIN_INTERVAL_MS 50
#define PORT_RUMBLE_DEADBAND        1536
#define PORT_RUMBLE_RETRY_MS        50

typedef struct {
    unsigned short target_left;
    unsigned short target_right;
    unsigned short sent_left;
    unsigned short sent_right;
    int sent_valid;           // 0 until the first confirmed send (or reset on disconnect)
    long long last_send_ms;   // monotonic ms of the last confirmed send
    long long retry_after_ms; // monotonic ms before next retry after a transient failure (0: none)
} port_rumble_slot;

static inline void port_rumble_reset(port_rumble_slot *s)
{
    s->target_left = 0;
    s->target_right = 0;
    s->sent_left = 0;
    s->sent_right = 0;
    s->sent_valid = 0;
    s->last_send_ms = 0;
    s->retry_after_ms = 0;
}

// Updates the desired motor speeds for this slot. Returns 1 if the target changed.
static inline int port_rumble_set_target(port_rumble_slot *s, unsigned short left, unsigned short right)
{
    if (s->target_left == left && s->target_right == right)
        return 0;
    s->target_left = left;
    s->target_right = right;
    return 1;
}

static inline int port_rumble_abs_diff(unsigned short a, unsigned short b)
{
    return a >= b ? (int)(a - b) : (int)(b - a);
}

// Decides whether the worker should send `(s->target_left, s->target_right)` right now.
// Returns 1 to send immediately.
// Returns 0 to wait; sets `*wait_ms_out` to the positive milliseconds until the next scheduled send (rate-limit
// deferral, retry backoff, or steady-state keepalive), or -1 if no timed wakeup is needed.
// `restart_ms`: > 0 to periodically re-send steady non-zero rumble (e.g. Linux Bluetooth HID duration keepalive),
//               0 to disable keepalive restarts.
static inline int port_rumble_next_action(const port_rumble_slot *s, long long now_ms, long long restart_ms,
    long long *wait_ms_out)
{
    *wait_ms_out = -1;
    const int target_on = s->target_left != 0 || s->target_right != 0;
    const int sent_on = s->sent_valid && (s->sent_left != 0 || s->sent_right != 0);

    // Nothing sent yet and nothing requested: stay idle.
    if (!s->sent_valid && !target_on)
        return 0;

    // Respect retry backoff after a transient send failure.
    if (s->retry_after_ms > now_ms) {
        *wait_ms_out = s->retry_after_ms - now_ms;
        return 0;
    }

    // Immediate start (OFF -> ON) or immediate stop (ON -> OFF).
    if (target_on != sent_on)
        return 1;

    // Both off: stay idle.
    if (!target_on)
        return 0;

    // Both on: send if either motor crossed 0 <-> non-zero or changed by at least PORT_RUMBLE_DEADBAND,
    // subject to PORT_RUMBLE_MIN_INTERVAL_MS.
    const int left_zero_flip = (s->target_left == 0) != (s->sent_left == 0);
    const int right_zero_flip = (s->target_right == 0) != (s->sent_right == 0);
    const int meaningful = left_zero_flip || right_zero_flip
        || port_rumble_abs_diff(s->target_left, s->sent_left) >= PORT_RUMBLE_DEADBAND
        || port_rumble_abs_diff(s->target_right, s->sent_right) >= PORT_RUMBLE_DEADBAND;

    const long long elapsed = now_ms - s->last_send_ms;
    if (meaningful) {
        if (elapsed >= PORT_RUMBLE_MIN_INTERVAL_MS)
            return 1;
        *wait_ms_out = PORT_RUMBLE_MIN_INTERVAL_MS - elapsed;
        return 0;
    }

    // Steady non-zero rumble: optionally re-send before hardware duration expires.
    if (restart_ms > 0) {
        if (elapsed >= restart_ms)
            return 1;
        *wait_ms_out = restart_ms - elapsed;
    }
    return 0;
}

static inline void port_rumble_mark_sent(port_rumble_slot *s, unsigned short left, unsigned short right,
    long long now_ms)
{
    s->sent_left = left;
    s->sent_right = right;
    s->sent_valid = 1;
    s->last_send_ms = now_ms;
    s->retry_after_ms = 0;
}

static inline void port_rumble_mark_failed(port_rumble_slot *s, long long now_ms)
{
    s->retry_after_ms = now_ms + PORT_RUMBLE_RETRY_MS;
}

#endif
