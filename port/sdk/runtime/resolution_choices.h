#pragma once
#include "menu_text.h"
#include "resolution_presets.h"

typedef struct {
    char value[24], label[48];
} port_resolution_choice;

static inline void port_add_resolution(port_resolution_choice *choices, int *count, unsigned w, unsigned h,
                                       int standard, int exact)
{
    if (!port_resolution_supported(w, h)) return;
    port_resolution_choice *choice = &choices[*count];
    choice->value[0] = 0;
    append_number(choice->value, sizeof(choice->value), w);
    append(choice->value, sizeof(choice->value), "x");
    append_number(choice->value, sizeof(choice->value), h);
    for (int i = 0; i < *count; ++i)
        if (same_text(choices[i].value, choice->value)) return;

    copy(choice->label, sizeof(choice->label), standard ? "16:9 " : "");
    if (exact) append(choice->label, sizeof(choice->label), "Native Display");
    else if (w == 3840 && h == 2160) append(choice->label, sizeof(choice->label), "4K");
    else {
        append_number(choice->label, sizeof(choice->label), h);
        append(choice->label, sizeof(choice->label), "p");
    }
    append(choice->label, sizeof(choice->label), " (");
    append(choice->label, sizeof(choice->label), choice->value);
    append(choice->label, sizeof(choice->label), ")");
    ++*count;
}

static inline unsigned port_aspect_ratio_width(unsigned display_w, unsigned display_h,
                                               const char *aspect, unsigned tier)
{
    if (aspect && same_text(aspect, "16:9")) return port_resolution_tier_width(16, 9, tier);
    if (aspect && same_text(aspect, "16:10")) return port_resolution_tier_width(16, 10, tier);
    if (aspect && same_text(aspect, "21:9")) {
        if (tier == 1440) return 3440;
        return port_resolution_tier_width(64, 27, tier);
    }
    return port_resolution_tier_width(display_w, display_h, tier);
}

static inline int port_resolution_choices_for_aspect(unsigned display_w, unsigned display_h,
                                                     const char *aspect, const char *current,
                                                     port_resolution_choice choices[PORT_RESOLUTION_CHOICES])
{
    static const unsigned tiers[PORT_RESOLUTION_TIERS] = { 540, 720, 900, 1080, 1440, 2160 };
    const int is_auto = !aspect || !*aspect || same_text(aspect, "auto");
    // "display": the size the display shows, whatever it is (the default)
    copy(choices[0].value, sizeof(choices[0].value), "display");
    copy(choices[0].label, sizeof(choices[0].label), "Display");
    copy(choices[1].value, sizeof(choices[1].value), "native");
    copy(choices[1].label, sizeof(choices[1].label), "Original (1152x640)");
    int count = 2;
    for (int i = 0; i < PORT_RESOLUTION_TIERS; ++i) {
        if (aspect && same_text(aspect, "16:10") && tiers[i] == 900)
            port_add_resolution(choices, &count, 1280, 800, 0, 0);
        port_add_resolution(choices, &count, port_aspect_ratio_width(display_w, display_h, aspect, tiers[i]),
                            tiers[i], 0, 0);
    }
    if (is_auto) port_add_resolution(choices, &count, display_w, display_h, 0, 1);
    for (int i = 0; i < count; ++i)
        if (same_text(choices[i].value, current)) return count;
    if (*current && text_length(current) < sizeof(choices[count].value)) {
        port_resolution_choice *custom = &choices[count++];
        copy(custom->value, sizeof(custom->value), current);
        copy(custom->label, sizeof(custom->label), "Custom (");
        append(custom->label, sizeof(custom->label), current);
        append(custom->label, sizeof(custom->label), ")");
    }
    return count;
}

// Both settings menus consume this ordered list of INI values and display labels.
static inline int port_resolution_choices(unsigned w, unsigned h, const char *current,
                                           port_resolution_choice choices[PORT_RESOLUTION_CHOICES])
{
    static const unsigned tiers[PORT_RESOLUTION_TIERS] = { 540, 720, 900, 1080, 1440, 2160 };
    copy(choices[0].value, sizeof(choices[0].value), "display");
    copy(choices[0].label, sizeof(choices[0].label), "Display");
    copy(choices[1].value, sizeof(choices[1].value), "native");
    copy(choices[1].label, sizeof(choices[1].label), "Original (1152x640)");
    int count = 2;
    for (int i = 0; i < PORT_RESOLUTION_TIERS; ++i)
        port_add_resolution(choices, &count, port_resolution_tier_width(w, h, tiers[i]), tiers[i], 0, 0);
    port_add_resolution(choices, &count, w, h, 0, 1);
    for (int i = 0; i < PORT_RESOLUTION_TIERS; ++i)
        port_add_resolution(choices, &count, port_resolution_tier_width(16, 9, tiers[i]), tiers[i], 1, 0);
    for (int i = 0; i < count; ++i)
        if (same_text(choices[i].value, current)) return count;
    if (*current && text_length(current) < sizeof(choices[count].value)) {
        port_resolution_choice *custom = &choices[count++];
        copy(custom->value, sizeof(custom->value), current);
        copy(custom->label, sizeof(custom->label), "Custom (");
        append(custom->label, sizeof(custom->label), current);
        append(custom->label, sizeof(custom->label), ")");
    }
    return count;
}
