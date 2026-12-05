#include "../include/port_start_menu_settings.h"
#include "../input/port_input.h"
#include "../xhv/xhv_voice.h"
#include "port_config.h"
#include "config_host.h"
#include "menu_text.h"
#include "port_runtime.h"

static xhv_voice_device g_mic_devices[XHV_VOICE_MAX_DEVICES];
static unsigned g_mic_device_count;

static const port_setting_descriptor k_display_rows[] = {
    { PORT_SETTING_WINDOW_MODE, "Window Mode", "Windowed, borderless (no frame, over the work area) or fullscreen.",
      { "windowed", "borderless", "fullscreen" }, { "Windowed", "Borderless", "Fullscreen" } },
    { PORT_SETTING_RESOLUTION, "Resolution", "The size the game renders at. 21:9 widens the view; menus and HUD stay 16:9.",
      { "display", "native", "1280x720", "1920x1080", "2560x1440", "3840x2160", "2560x1080", "3440x1440" },
      { "Display", "Native (1152x640)", "720p (1280x720)", "1080p (1920x1080)", "1440p (2560x1440)", "4K (3840x2160)",
        "21:9 (2560x1080)", "21:9 (3440x1440)" } },
    { PORT_SETTING_FPS_CAP, "FPS Cap", "Frames a second. Above 30 the frames between the game's ticks are blended.",
      { "30", "60", "120", "144", "240", "0" }, { "30", "60", "120", "144", "240", "Uncapped" } },
    { PORT_SETTING_VSYNC, "VSync", "Waits for the display's refresh. Auto: on at 30 FPS, off above.",
      { "auto", "1", "0" }, { "Auto", "On", "Off" } },
};

static const port_setting_descriptor k_graphics_rows[] = {
    { PORT_SETTING_RES_SCALE, "Resolution Scale", "Draws the game at 1, 2 or 3 times its own resolution.",
      { "1", "2", "3" }, { "1x (Native)", "2x (1440p)", "3x (4K)" } },
    { PORT_SETTING_HD_TEXT, "HD Text", "Use high-resolution fonts in menus and the Guide when available.",
      { "0", "1" }, { "Off", "On" } },
    { PORT_SETTING_HD_ASSETS, "HD Assets", "Use high-resolution assets for weapons and vehicles when available. Applies now.",
      { "0", "1" }, { "Off", "On" } },
    { PORT_SETTING_DRAW_DISTANCE, "Draw Distance", "Extends object and decorator visibility and keeps higher object detail farther away.",
      { "1", "2", "4" }, { "Original", "High (2x)", "Ultra (4x)" } },
    { PORT_SETTING_ANISOTROPY, "Anisotropic Filtering", "Sharpens textures viewed at oblique angles.",
      { "0", "4", "8", "16" }, { "Original", "4x", "8x", "16x" } },
    { PORT_SETTING_SHADOW_RES, "Shadow Resolution", "Increases dynamic shadow map resolution.",
      { "512", "1024", "2048" }, { "Original (512)", "High (1024)", "Ultra (2048)" } },
    { PORT_SETTING_SPLITSCREEN_QUALITY, "Split-Screen Quality", "Keeps full single-player graphics detail in split-screen instead of console reductions.",
      { "0", "1" }, { "Original", "Full" } },
};

static const port_setting_descriptor k_gameplay_rows[] = {
    { PORT_SETTING_SPLITSCREEN_SYMMETRIC_HUD, "Split-Screen HUD Margins", "Symmetric gives each player equal margins. Retail TV uses the outer edges of the display.",
      { "0", "1" }, { "Retail TV", "Symmetric" } },
    { PORT_SETTING_COOP_4P, "4-Player Campaign Co-op", "Allows up to 4 players in local and System Link campaign co-op.",
      { "0", "1" }, { "Off", "On" } },
};

static const port_setting_descriptor k_audio_network_rows[] = {
    { PORT_SETTING_MIC_DEVICE, "Microphone", "Voice chat input device for multiplayer and co-op.",
      { "off", "default" }, { "Off", "System Default" } },
    { PORT_SETTING_LAN, "System Link (LAN)", "System Link games with other PCs on this network.",
      { "1", "0" }, { "On", "Off" } },
};

// The Keyboard & Mouse page's settings ([input]): what the mouse does, the crouch key's mode and the preset the
// bindings start from. The mouse decimal rows have no list: they step by tenths (decimal_setting_step).
static const port_setting_descriptor k_kbm_rows[] = {
    { PORT_SETTING_KBM_PRESET, "Preset",
      "Modern, or Classic (grenade on the right mouse button, zoom on the middle one). Sets every binding.",
      { "modern", "classic" }, { "Modern", "Classic" } },
    { PORT_SETTING_MOUSE_SENSITIVITY, "Mouse Sensitivity",
      "How far the view turns for the mouse's motion: 0.1 to 10.0 (raw mouse: 1.0 is 0.022 degrees a count).",
      { 0 }, { 0 } },
    { PORT_SETTING_MOUSE_ACCELERATION, "Mouse Acceleration",
      "Scales mouse look speed up with faster movement: Off (0.0) to 2.0.",
      { 0 }, { 0 } },
    { PORT_SETTING_MOUSE_ZOOM_SENSITIVITY, "Zoom Sensitivity",
      "Mouse look sensitivity multiplier while zoomed or scoped: 0.1x to 3.0x (1.0x: unchanged).",
      { 0 }, { 0 } },
    { PORT_SETTING_MOUSE_VEHICLE_SENSITIVITY, "Vehicle Sensitivity",
      "Mouse look sensitivity multiplier while in a vehicle seat: 0.1x to 3.0x (1.0x: unchanged).",
      { 0 }, { 0 } },
    { PORT_SETTING_RAW_MOUSE, "Raw Mouse",
      "On: the mouse turns the view by its own motion, with no acceleration or dead zone. Off: it moves a right stick.",
      { "1", "0" }, { "On", "Off" } },
    { PORT_SETTING_INVERT_MOUSE_Y, "Invert Mouse Y",
      "On: moving the mouse forward looks down. A controller keeps its profile's own setting.", { "0", "1" },
      { "Off", "On" } },
    { PORT_SETTING_CROUCH_HOLD, "Crouch Mode",
      "Hold: crouch while the key is down. Toggle: a press crouches and the next stands (so does a jump).",
      { "1", "0" }, { "Hold", "Toggle" } },
};
#define ROW_COUNT(rows) (int)(sizeof(rows) / sizeof((rows)[0]))
static const port_settings_category k_categories[] = {
    { "Display", "Window mode, output resolution and frame pacing.", k_display_rows, ROW_COUNT(k_display_rows), 0 },
    { "Graphics", "Image quality, draw distance and split-screen detail.", k_graphics_rows, ROW_COUNT(k_graphics_rows), 0 },
    { "Gameplay / HUD", "Player options and split-screen HUD margins.", k_gameplay_rows, ROW_COUNT(k_gameplay_rows), 0 },
    { "Audio & Network", "Voice chat and multiplayer connectivity.", k_audio_network_rows, ROW_COUNT(k_audio_network_rows), 0 },
    { "Keyboard & Mouse", "Mouse look, crouch behavior and key bindings.", k_kbm_rows, ROW_COUNT(k_kbm_rows), 1 },
};

PORT_MS_ABI const port_settings_category *port_settings_categories(int *count)
{
    *count = ROW_COUNT(k_categories);
    return k_categories;
}

#define SENSITIVITY_STEP 10 // hundredths: mouse decimal settings step by 0.1

static int setting_value_count(const port_setting_descriptor *row)
{
    int count = 0;
    while (count < PORT_SETTING_VALUES && row->values[count] != 0)
        count++;
    return count;
}

// The index of `value` among the row's values, -1 when it is none of them (halo3.ini may hold another: fps_cap 75).
static int setting_index(const port_setting_descriptor *row, const char *value)
{
    for (int i = 0; i < setting_value_count(row); i++)
        if (same_text(row->values[i], value))
            return i;
    return -1;
}

static int is_decimal_setting(int setting)
{
    return setting == PORT_SETTING_MOUSE_SENSITIVITY || setting == PORT_SETTING_MOUSE_ACCELERATION ||
           setting == PORT_SETTING_MOUSE_ZOOM_SENSITIVITY || setting == PORT_SETTING_MOUSE_VEHICLE_SENSITIVITY;
}

static int mic_voice_disabled(void)
{
    const char *v = port_config_host_getenv("HALO3_VOICE");
    return v != 0 && same_text(v, "0");
}

static int mic_test_tone_active(void)
{
    const char *v = port_config_host_getenv("HALO3_VOICE_TEST_TONE");
    return v != 0 && same_text(v, "1");
}

static void mic_setting_detail(const char *value, char *out, unsigned long capacity)
{
    if (value[0] == 0 || same_text(value, "off")) {
        copy(out, capacity, "Off");
        return;
    }
    if (same_text(value, "default")) {
        copy(out, capacity, "System Default");
        return;
    }
    for (unsigned i = 0; i < g_mic_device_count; i++) {
        if (same_text(g_mic_devices[i].id, value)) {
            copy(out, capacity, g_mic_devices[i].name);
            return;
        }
    }
    copy(out, capacity, value);
}

static int mic_setting_step(int step)
{
    char value[PORT_CONFIG_VALUE];
    port_config_value(PORT_SETTING_MIC_DEVICE, value, sizeof(value));
    const int count = 2 + (int)g_mic_device_count;
    int index = -1;
    if (value[0] == 0 || same_text(value, "off"))
        index = 0;
    else if (same_text(value, "default"))
        index = 1;
    else {
        for (unsigned i = 0; i < g_mic_device_count; i++) {
            if (same_text(g_mic_devices[i].id, value)) {
                index = 2 + (int)i;
                break;
            }
        }
    }
    const int next = index < 0 ? (step > 0 ? 0 : count - 1) : ((index + step) % count + count) % count;
    const char *target = next == 0 ? "off" : next == 1 ? "default" : g_mic_devices[next - 2].id;
    return port_config_set(PORT_SETTING_MIC_DEVICE, target) > 0;
}

// A mouse decimal setting in hundredths, as the game uses it now.
static unsigned long decimal_setting_now(int setting)
{
    switch (setting) {
    case PORT_SETTING_MOUSE_ACCELERATION:
        return (unsigned long)(port_config_mouse_acceleration() * 100.0f + 0.5f);
    case PORT_SETTING_MOUSE_ZOOM_SENSITIVITY:
        return (unsigned long)(port_config_mouse_zoom_sensitivity() * 100.0f + 0.5f);
    case PORT_SETTING_MOUSE_VEHICLE_SENSITIVITY:
        return (unsigned long)(port_config_mouse_vehicle_sensitivity() * 100.0f + 0.5f);
    default:
        return (unsigned long)(port_config_mouse_sensitivity() * 100.0f + 0.5f);
    }
}

// Hundredths as halo3.ini takes them: "1.0", "2.5", "0.75".
static void sensitivity_text(unsigned long hundredths, char *out, unsigned long capacity)
{
    out[0] = 0;
    append_number(out, capacity, hundredths / 100ul);
    append(out, capacity, ".");
    append_number(out, capacity, hundredths / 10ul % 10ul);
    if (hundredths % 10ul != 0)
        append_number(out, capacity, hundredths % 10ul);
}

// How a mouse decimal setting shows on the Keyboard & Mouse page.
static void decimal_setting_detail(int setting, char *out, unsigned long capacity)
{
    const unsigned long hundredths = decimal_setting_now(setting);
    if (setting == PORT_SETTING_MOUSE_ACCELERATION && hundredths == 0ul) {
        copy(out, capacity, "Off");
        return;
    }
    sensitivity_text(hundredths, out, capacity);
    if (setting == PORT_SETTING_MOUSE_ZOOM_SENSITIVITY || setting == PORT_SETTING_MOUSE_VEHICLE_SENSITIVITY)
        append(out, capacity, "x");
}

// A mouse decimal setting a tenth up (`step` 1) or down (-1), within its bounds (no wrap: a scale, not a list; a value
// between tenths goes to the next tenth). Returns whether it changed.
static int decimal_setting_step(int setting, int step)
{
    unsigned long min_v = 10ul, max_v = 1000ul;
    if (setting == PORT_SETTING_MOUSE_ACCELERATION) {
        min_v = 0ul;
        max_v = 200ul;
    } else if (setting == PORT_SETTING_MOUSE_ZOOM_SENSITIVITY || setting == PORT_SETTING_MOUSE_VEHICLE_SENSITIVITY) {
        min_v = 10ul;
        max_v = 300ul;
    }
    const unsigned long now = decimal_setting_now(setting);
    unsigned long next;
    if (step > 0) {
        next = now / SENSITIVITY_STEP * SENSITIVITY_STEP + SENSITIVITY_STEP;
        if (next > max_v)
            next = max_v;
    } else {
        const unsigned long snapped =
            (now + SENSITIVITY_STEP - 1) / SENSITIVITY_STEP * SENSITIVITY_STEP;
        next = snapped > SENSITIVITY_STEP ? snapped - SENSITIVITY_STEP : 0ul;
        if (next < min_v)
            next = min_v;
    }
    char text[16];
    sensitivity_text(next, text, sizeof(text));
    return port_config_set(setting, text) > 0;
}

// Steps setting `setting` to the next (`step` 1) or previous (-1) of its row's values (one it has not: to the first,
// or the last). The keyboard preset applies its bindings with it. Returns whether it changed.
static int setting_step(const port_setting_descriptor *row, int step)
{
    const int setting = row->setting;
    if (port_config_locked(setting))
        return 0;
    if (setting == PORT_SETTING_MIC_DEVICE) {
        if (mic_voice_disabled() || mic_test_tone_active())
            return 0;
        return mic_setting_step(step);
    }
    if (is_decimal_setting(setting))
        return decimal_setting_step(setting, step);
    char value[PORT_CONFIG_VALUE];
    port_config_value(setting, value, sizeof(value));
    const int count = setting_value_count(row), index = setting_index(row, value);
    const int next = index < 0 ? (step > 0 ? 0 : count - 1) : ((index + step) % count + count) % count;
    if (setting == PORT_SETTING_KBM_PRESET)
        return port_config_apply_kbm_preset(port_kbm_preset_of(row->values[next], text_length(row->values[next])));
    return port_config_set(setting, row->values[next]) > 0;
}

// A setting's row: its value, whether it can change and why not, what it does.
static void setting_item(const port_setting_descriptor *row, port_settings_row *item)
{
    char *locked_why = item->hint;
    const unsigned long why_capacity = sizeof(item->hint);
    item->id = PORT_ROW_SETTING;
    item->arg = (unsigned long)row->setting;
    copy(item->text, sizeof(item->text), row->label);
    char value[PORT_CONFIG_VALUE];
    port_config_value(row->setting, value, sizeof(value));
    const int index = setting_index(row, value);
    if (is_decimal_setting(row->setting))
        decimal_setting_detail(row->setting, item->detail, sizeof(item->detail));
    else if (row->setting == PORT_SETTING_MIC_DEVICE)
        mic_setting_detail(value, item->detail, sizeof(item->detail));
    else
        copy(item->detail, sizeof(item->detail), index >= 0 ? row->names[index] : value);
    const int restart = port_config_restart_pending(row->setting);

    item->enabled = !port_config_locked(row->setting);
    copy(locked_why, why_capacity, "Set for this launch by ");
    append(locked_why, why_capacity, port_config_variable(row->setting));
    append(locked_why, why_capacity, ": a launch option wins over the settings.");

    if (row->setting == PORT_SETTING_MIC_DEVICE) {
        if (mic_voice_disabled()) {
            copy(item->detail, sizeof(item->detail), "Off");
            item->enabled = 0;
            copy(locked_why, why_capacity, "Disabled for this launch by HALO3_VOICE=0.");
        } else if (mic_test_tone_active()) {
            copy(item->detail, sizeof(item->detail), "Test Voice");
            item->enabled = 0;
            copy(locked_why, why_capacity, "Set for this launch by HALO3_VOICE_TEST_TONE=1.");
        }
    }
    if (row->setting == PORT_SETTING_RES_SCALE) {
        char resolution[PORT_CONFIG_VALUE];
        port_config_value(PORT_SETTING_RESOLUTION, resolution, sizeof(resolution));
        if (!same_text(resolution, "native")) {
            copy(item->detail, sizeof(item->detail), "1x (Custom Resolution)");

            item->enabled = 0;
            copy(locked_why, why_capacity, "Resolution Scale applies when Resolution is set to Native.");
        }
    }
    if (!item->enabled) return;
    copy(item->hint, sizeof(item->hint), row->about);
    append(item->hint, sizeof(item->hint), port_config_live(row->setting) ? " Applies now."
                                             : restart ? " Restart Halo 3 to apply the change."
                                                       : " Applies when Halo 3 starts.");
}

PORT_MS_ABI int port_settings_is_pane(int name)
{
    return name >= PORT_SETTINGS_PANE_ID && name < PORT_SETTINGS_PANE_ID + ROW_COUNT(k_categories);
}

PORT_MS_ABI int port_settings_row_count(int category)
{
    if ((unsigned)category >= ROW_COUNT(k_categories))
        return 0;
    const port_settings_category *c = &k_categories[category];
    return c->row_count + (c->has_bindings ? PORT_KBM_ACTION_COUNT + 1 : 0);
}

PORT_MS_ABI void port_settings_prepare(int category)
{
    const port_settings_category *c = &k_categories[category];
    for (int i = 0; i < c->row_count; ++i)
        if (c->rows[i].setting == PORT_SETTING_MIC_DEVICE)
            g_mic_device_count = xhv_voice_devices(g_mic_devices, XHV_VOICE_MAX_DEVICES);
}

PORT_MS_ABI int port_settings_read(int category, int index, int focused, int slot, int capturing, port_settings_row *row)
{
    if (index < 0 || index >= port_settings_row_count(category))
        return 0;
    __builtin_memset(row, 0, sizeof(*row));
    const port_settings_category *c = &k_categories[category];
    if (index < c->row_count) {
        setting_item(&c->rows[index], row);
        return 1;
    }
    const int action = index - c->row_count;
    if (action == PORT_KBM_ACTION_COUNT) {
        row->id = PORT_ROW_RESET;
        row->enabled = 1;
        copy(row->text, sizeof(row->text), "Reset KBM Defaults");
        copy(row->hint, sizeof(row->hint), "Restore mouse settings and all bindings for the selected preset.");
        return 1;
    }
    row->id = PORT_ROW_BINDING;
    row->arg = action;
    row->enabled = !port_kbm_action_fixed(action);
    copy(row->text, sizeof(row->text), port_kbm_action_label(action));
    port_kbm_bindings bindings;
    port_config_kbm_bindings(&bindings);
    const unsigned char *codes = bindings.codes[action];
    if (capturing) {
        copy(row->detail, sizeof(row->detail), "Press a key...");
        copy(row->hint, sizeof(row->hint), "Press a key or mouse button. Delete clears this binding. Esc cancels.");
    } else {
        if (focused && row->enabled) {
            for (int i = 0; i < PORT_KBM_BINDS; ++i) {
                if (i) append(row->detail, sizeof(row->detail), " / ");
                if (i == slot) append(row->detail, sizeof(row->detail), "[");
                append(row->detail, sizeof(row->detail), codes[i] ? port_kbm_code_label(codes[i]) : "-");
                if (i == slot) append(row->detail, sizeof(row->detail), "]");
            }
        } else {
            port_kbm_format_label(codes, row->detail, sizeof(row->detail));
        }
        copy(row->hint, sizeof(row->hint), row->enabled ?
            "Choose the primary or alternate with Left / Right. Select to change the binding." :
            "Escape always opens the pause menu and cancels binding capture.");
    }
    return 1;
}

PORT_MS_ABI int port_settings_change(int category, int index, int step)
{
    port_settings_row row;
    if (!port_settings_read(category, index, 0, 0, 0, &row) || !row.enabled)
        return 0;
    int changed = 0;
    if (row.id == PORT_ROW_SETTING) {
        changed = setting_step(&k_categories[category].rows[index], step);
        if (changed && row.arg == PORT_SETTING_MIC_DEVICE)
            xhv_voice_refresh();
    } else if (row.id == PORT_ROW_RESET) {
        changed = port_config_apply_kbm_preset(port_config_kbm_preset());
        const port_settings_category *c = &k_categories[category];
        for (int i = 0; i < c->row_count; ++i) {
            int setting = c->rows[i].setting;
            if (setting != PORT_SETTING_KBM_PRESET && !port_config_locked(setting))
                changed |= port_config_set(setting, port_config_default(setting)) > 0;
        }
    }
    if (changed) port_config_save();
    return changed;
}

PORT_MS_ABI void port_settings_reset_defaults(void)
{
    int changed = 0;
    for (int c = 0; c < ROW_COUNT(k_categories); ++c) {
        if (k_categories[c].has_bindings) continue;
        for (int i = 0; i < k_categories[c].row_count; ++i) {
            const int setting = k_categories[c].rows[i].setting;
            if (!port_config_locked(setting) && port_config_set(setting, port_config_default(setting)) > 0) {
                changed = 1;
                if (setting == PORT_SETTING_MIC_DEVICE) xhv_voice_refresh();
            }
        }
    }
    if (changed) port_config_save();
}

PORT_MS_ABI int port_settings_bind(int action, int slot, int code)
{
    port_kbm_bindings bindings;
    port_kbm_assign_result result;
    port_config_kbm_bindings(&bindings);
    if (!port_kbm_assign(&bindings, action, slot, code == k_port_key_delete ? PORT_KBM_NONE : code, &result))
        return 0;
    if (result.changed && port_config_set_kbm_bindings(&bindings) > 0) port_config_save();
    const char *trace = port_config_host_getenv("HALO3_KBM_TRACE");
    if (trace && same_text(trace, "1")) {
        port_write_error("settings: capture ");
        port_write_error(port_kbm_code_name(code));
        port_write_error(" for ");
        port_write_error(port_kbm_action_key(action));
        port_write_error("\n");
    }
    return 1;
}
