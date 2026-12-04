// PC categories use the retail Game Controls screen tag. The screen's identity
// stays separate so the window manager can restore its parent's breadcrumb.
#include <new>
#include "interface/c_gui_list_widget.h"
#include "interface/c_gui_text_widget.h"
#include "interface/c_gui_group_widget.h"
#include "interface/gui_data.h"
#include "interface/gui_widget_tree.h"
#include "interface/gui_screens/start_menu/start_menu_pane_screen_widget.h"
#include "interface/gui_screens/start_menu/start_menu_string_ids.h"
#include "interface/user_interface_memory.h"
#include "interface/user_interface_messages.h"
#include "interface/user_interface_sound.h"
#include "tag_files/string_ids.h"
#include "tag_files/tag_groups.h"
#include "interface/list_widget_definition.h"
#include "interface/group_widget_definition.h"
#include "interface/c_gui_bitmap_widget.h"
#include "interface/c_gui_widget.h"
#include "interface/bitmap_widget_definition.h"
#include "text/ascii_wchar_conversion.h"
#include "text/unicode.h"
#include "port_start_menu_settings.h"
#include "input/kbm_bindings.h"
extern const s_tag_block *port_get_screen_widget_groups(long name);
extern long g_port_list_extra_rows, g_port_list_extra_rows_name; // tu/interfacelibxbox/c_gui_widget.cpp

namespace {
const long k_look_inversion = 0x10114;
const long k_display_group = 0x10012;
const long k_items = _start_menu_string_start_menu_items;
const long k_label = _start_menu_string_display_name;
const long k_hint = _start_menu_string_description;
const long k_value = _string_id_value;
// Rows the settings list shows beyond the retail Game Controls screen's, with its description moved down under them.
const long k_extra_rows = 4;

class c_pc_settings_data : public c_gui_ordered_data
{
public:
    explicit c_pc_settings_data(int category) : category(category) {}
    long get_current_item_count_internal() override { return port_settings_row_count(category); }

    bool read(long element, port_settings_row &row)
    {
        return port_settings_read(category, element, element == selected, slot, element == capturing, &row);
    }

    void get_column_names(long *columns, long *count) override
    {
        columns[0] = k_label;
        columns[1] = k_value;
        columns[2] = k_hint;
        *count = 3;
    }

    bool get_text_value(long element, long column, c_static_wchar_string<1024> *out) override
    {
        port_settings_row row;
        if (!read(element, row)) return false;
        const char *text = column == k_label || column == _string_id_name ? row.text :
            column == k_value ? row.detail : column == k_hint ? row.hint : nullptr;
        if (!text) return false;
        if (column == k_hint && notice && element == selected) text = notice;
        ascii_string_to_wchar_string(text, out->m_string, 1024, 0);
        return true;
    }

    bool get_string_id_value(long element, long column, long *value) override
    {
        if (column != k_display_group || element == NONE || help_group == NONE) return false;
        *value = help_group;
        return true;
    }

    bool get_integer_value(long element, long column, long *out) override
    {
        port_settings_row row;
        if (!read(element, row)) return false;
        if (column == PORT_SETTINGS_KIND_COLUMN) *out = row.id;
        else if (column == PORT_SETTINGS_ARG_COLUMN) *out = row.arg;
        else if (column == PORT_SETTINGS_ENABLED_COLUMN) *out = row.enabled;
        else return false;
        return true;
    }

    long help_group = NONE;
    int category, slot = 0;
    long selected = NONE, capturing = NONE;
    const char *notice = nullptr;
};

class c_pc_settings_pane : public c_start_menu_pane_screen_widget
{
public:
    explicit c_pc_settings_pane(long name) :
        c_start_menu_pane_screen_widget(name, NONE), category(name - PORT_SETTINGS_PANE_ID) {}

    void reload_assets() override
    {
        m_core_definition.name = _start_menu_string_start_menu_settings_controls;
        g_port_list_extra_rows = k_extra_rows;
        g_port_list_extra_rows_name = k_items;
        c_gui_screen_widget::reload_assets();
        g_port_list_extra_rows = 0;
        g_port_list_extra_rows_name = -1;
        m_name = PORT_SETTINGS_PANE_ID + category;
    }

    void initialize_datasource() override
    {
        c_gui_screen_widget::initialize_datasource();
        list = get_child_list_widget(k_items);
        if (!list) return;
        void *storage = user_interface_malloc_tracked(sizeof(c_pc_settings_data), nullptr, 0);
        if (!storage) return;
        rows = new (storage) c_pc_settings_data(category);
        // Reuse the help group of Look Inversion (plain descriptive text).
        auto *stock = list->get_data();
        if (stock) {
            for (long h = stock->get_first_element_handle(); h != NONE; h = stock->get_next_element_handle(h)) {
                long name, group;
                if (stock->get_string_id_value(h, _string_id_name, &name) &&
                    stock->get_string_id_value(h, k_display_group, &group)) {
                    if (name == k_look_inversion) rows->help_group = group;
                }
            }
        }
        rows->initialize(PORT_SETTINGS_PANE_ID + category);
        list->m_datasource_name = rows->get_name();
        add_datasource(rows);
        port_settings_prepare(category);
        if (rows->get_current_item_count() > list->get_item_count(false))
            add_scroll_indicators();
        if (auto *title = (c_gui_text_widget *)get_child_widget(_gui_text_widget, _string_id_title)) {
            title->definition.string_list = PORT_SETTINGS_TITLE_ID + category;
            title->definition.core.flags |= 0x40; // uppercase, like the localized retail titles
        }
        // Keep the two-column skin, but read live text rather than localized string IDs.
        for (auto *item = list->get_children(); item; item = item->get_next()) {
            for (auto *child = item->get_children(); child; child = child->get_next()) {
                if (child->get_type() != _gui_text_widget) continue;
                auto *text = (c_gui_text_widget *)child;
                if (text->definition.string_list == _string_id_name || text->definition.string_list == k_value)
                    text->definition.core.flags = (text->definition.core.flags & ~0x100) | 0x80;
            }
        }
    }

    bool get_string_by_string_id(long id, c_static_wchar_string<1024> *out) override
    {
        if (id == PORT_SETTINGS_TITLE_ID + category) {
            int count;
            ascii_string_to_wchar_string(port_settings_categories(&count)[category].title, out->m_string, 1024, 0);
            return true;
        }
        return c_gui_screen_widget::get_string_by_string_id(id, out);
    }

    void dispose() override
    {
        port_settings_cancel(get_screen_index());
        rows = nullptr;
        list = nullptr;
        c_gui_screen_widget::dispose();
    }

    bool handle_list_item_chosen(const c_controller_input_message *, long name,
        c_gui_list_item_widget *item, c_gui_data *data) override
    {
        if (!rows || name != k_items || data != rows) return false;
        const long element = item->get_element_handle();
        port_settings_row row;
        if (!rows->read(element, row) || !row.enabled) return false;
        rows->notice = nullptr;
        if (row.id == PORT_ROW_BINDING) {
            rows->capturing = element;
            port_settings_listen(get_screen_index());
        } else {
            port_settings_change(category, element, 1);
            if (row.id == PORT_ROW_RESET) rows->notice = "Every binding is back to its preset default.";
        }
        return true;
    }

    bool handle_controller_input_message(const c_controller_input_message *message) override
    {
        const auto event = message->get_event_type();
        if (rows && rows->capturing != NONE) {
            if (event == _event_type_button_press && message->get_component() == _controller_component_button_b)
                finish_capture(k_port_key_escape);
            return true;
        }
        if (rows && (event == _event_type_tab_left || event == _event_type_tab_right)) {
            const long element = list->get_focused_element_handle();
            port_settings_row row;
            if (rows->read(element, row) && row.enabled) {
                if (row.id == PORT_ROW_BINDING) rows->slot = (rows->slot + 1) % PORT_KBM_BINDS;
                else if (row.id == PORT_ROW_SETTING) port_settings_change(category, element, event == _event_type_tab_left ? -1 : 1);
                rows->notice = nullptr;
            }
            return true;
        }
        return c_start_menu_pane_screen_widget::handle_controller_input_message(message);
    }

    void update(unsigned long time) override
    {
        if (rows) {
            const int code = port_settings_take_key(get_screen_index());
            if (code && rows->capturing != NONE) finish_capture(code);
            const long selected = list->get_focused_element_handle();
            if (selected != rows->selected) {
                rows->notice = nullptr;
                rows->selected = selected;
                rows->slot = 0;
            }
        }
        c_start_menu_pane_screen_widget::update(time);
        auto *group = m_current_display_group_widgets[_display_group_type_group];
        if (rows && group) {
            auto *help = static_cast<c_gui_text_widget *>(gui_widget_find_child_by_name(group, _gui_text_widget));
            if (help) {
                move_below_rows(help);
                help->definition.string_id = k_items;
                help->definition.string_list = k_hint;
                help->definition.core.flags = (help->definition.core.flags & ~0x100) | 0x80;
            }
        }
        // Dim the text on recycled rows. The item and its focus bar need both focus transitions.
        if (rows) {
            for (auto *child = list->get_children(); child; child = child->get_next()) {
                if (child->get_type() != _gui_list_item_widget) continue;
                auto *item = static_cast<c_gui_list_item_widget *>(child);
                port_settings_row row;
                if (!rows->read(item->get_element_handle(), row)) continue;
                for (auto *text = item->get_children(); text; text = text->get_next()) {
                    if (text->get_type() == _gui_text_widget && text->get_enabled() != !!row.enabled)
                        text->set_enabled(row.enabled);
                }
            }
        }
    }

    void update_render_state(unsigned long time) override
    {
        c_start_menu_pane_screen_widget::update_render_state(time);
        if (!rows) return;
        for (auto *item = list->get_children(); item; item = item->get_next()) {
            if (item->get_type() != _gui_list_item_widget) continue;
            c_gui_text_widget *label = nullptr, *value = nullptr;
            for (auto *child = item->get_children(); child; child = child->get_next()) {
                if (child->get_type() != _gui_text_widget || child->get_enabled()) continue;
                auto *text = static_cast<c_gui_text_widget *>(child);
                if (text->definition.string_list == _string_id_name) label = text;
                if (text->definition.string_list == k_value) value = text;
            }
            // The retail skin supplies a disabled tint only for the name column.
            if (label && value)
                value->get_animated_state()->color = label->get_animated_state()->color;
        }
    }

private:
    // The description under the list's last row (as far below it as the retail text sits below the seventh), once.
    void move_below_rows(c_gui_widget *help)
    {
        const real_rectangle2d *first = nullptr, *second = nullptr;
        long count = 0;
        for (auto *item = list->get_children(); item; item = item->get_next()) {
            if (item->get_type() != _gui_list_item_widget) continue;
            const real_rectangle2d *bounds = &item->get_core_definition()->authored_bounds;
            if (count == 0) first = bounds;
            else if (count == 1) second = bounds;
            count++;
        }
        if (count <= k_extra_rows + 1 || !first || !second) return;
        const float step = second->y0 - first->y0;
        auto *core = help->get_core_definition();
        auto &bounds = core->authored_bounds;
        if (step <= 0.0f || (help == moved_help && bounds.y0 == moved_y0)) return; // already moved
        const float shift = step * (float)k_extra_rows;
        bounds.y0 += shift;
        bounds.y1 += shift;
        moved_help = help;
        moved_y0 = bounds.y0;
        core->current_bounds = bounds;
        scale_and_position_rectangle_for_display_resolution(_gui_text_widget, &core->current_bounds,
            static_cast<e_widget_anchoring>(core->unknown));
    }

    void add_scroll_indicators()
    {
        // The Emblem picker has Start Menu's vertical scroll arrow art and animations.
        const auto *groups = port_get_screen_widget_groups(_start_menu_string_start_menu_settings_appearance_emblem);
        if (!groups) return;
        auto *group = static_cast<const s_group_widget_block *>((void *)groups->address);
        for (long i = 0; i < groups->count; ++i) {
            const auto *definition = &group[i].definition;
            if (!definition->list_widgets.count && group[i].group_widget_template.index != NONE)
                definition = TAG_GET('grup', s_group_widget_definition, group[i].group_widget_template.index);
            auto *blocks = static_cast<const s_list_widget_block *>((void *)definition->list_widgets.address);
            for (long j = 0; j < definition->list_widgets.count; ++j) {
                const auto *donor = &blocks[j].definition;
                if (donor->previous.index == NONE && blocks[j].list_widget_template.index != NONE)
                    donor = TAG_GET('lst3', s_list_widget_definition, blocks[j].list_widget_template.index);
                if (donor->previous.index == NONE || donor->next.index == NONE) continue;
                list->m_definition.more_items_preceeding_bitmap_index = donor->previous.index;
                list->m_definition.more_items_following_bitmap_index = donor->next.index;
                list->create_and_add_additional_items_indicators_bitmaps();
                for (auto *item = list->get_children(); item; item = item->get_next()) {
                    if (item->get_type() != _gui_list_item_widget) continue;
                    long index = static_cast<c_gui_list_item_widget *>(item)->get_list_item_index();
                    auto *indicator = index == 0 ? list->get_more_items_preceeding_indicator() :
                        index == list->get_item_count(false) - 1 ? list->get_more_items_following_indicator() : nullptr;
                    auto *bar = gui_widget_find_child_by_name(item, _gui_bitmap_widget);
                    if (!bar || !indicator) continue;
                    auto *core = indicator->get_core_definition();
                    const auto &row = bar->get_core_definition()->authored_bounds;
                    auto &bounds = core->authored_bounds;
                    const float width = bounds.x1 - bounds.x0, height = bounds.y1 - bounds.y0;
                    bounds.x0 = row.x1 + width * 0.25f;
                    bounds.y0 = (row.y0 + row.y1 - height) * 0.5f;
                    bounds.x1 = bounds.x0 + width;
                    bounds.y1 = bounds.y0 + height;
                    core->current_bounds = bounds;
                    scale_and_position_rectangle_for_display_resolution(_gui_bitmap_widget, &core->current_bounds,
                        static_cast<e_widget_anchoring>(core->unknown));
                }
                return;
            }
        }
    }

    bool controller_event_should_go_to_parent(const c_controller_input_message *) override { return false; }
    void finish_capture(int code)
    {
        port_settings_row row;
        if (rows->read(rows->capturing, row)) {
            if (code == k_port_key_escape) rows->notice = "Not changed.";
            else if (!port_settings_bind(row.arg, rows->slot, code)) rows->notice = "That key is reserved.";
        }
        port_settings_cancel(get_screen_index());
        rows->capturing = NONE;
    }
    int category;
    c_pc_settings_data *rows = nullptr;
    c_gui_list_widget *list = nullptr;
    c_gui_widget *moved_help = nullptr; // move_below_rows's description, at moved_y0
    float moved_y0 = 0.0f;
};
}

c_gui_screen_widget *port_allocate_settings_pane(long name)
{
    void *storage = user_interface_malloc_tracked(sizeof(c_pc_settings_pane), nullptr, 0);
    return storage ? new (storage) c_pc_settings_pane(name) : nullptr;
}
