// Single source of truth for the current PC release version and its launch MOTD popup card.
// Shown once per version on interactive main-menu launch (set HALO3_SHOW_UPDATE_TOAST=1 to preview again,
// or 0 to suppress).
#pragma once

#define PORT_RELEASE_VERSION "v0.10.0"
#define PORT_RELEASE_MOTD_HEADER "HALO 3 UPDATED"
#define PORT_RELEASE_MOTD_SUBTITLE "TITLE UPDATE " PORT_RELEASE_VERSION

typedef struct {
    const char *heading;
    const char *detail;
} port_release_note_item;

static const port_release_note_item k_port_release_notes[] = {
    { "Big Performance Boost",
      "Major CPU and Vulkan rendering optimizations deliver significantly higher frame rates and smoother pacing in heavy firefights and multiplayer." },
    { "4K HD Assets",
      "HD Text is now HD Assets, adding crisp 4K lobby banners for all 34 campaign and multiplayer maps alongside HD fonts and logos. Toggling it updates banners live." },
    { "AMD & Graphics Fixes",
      "Fixed black frames on recent AMD Windows drivers and resolved a lighting exposure issue during level transitions." },
    { "Multiplayer Stability",
      "Fixed a vehicle syncing bug in online and System Link matches." },
};
