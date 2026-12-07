#pragma once
#include "interface/gui_widget_enums.h"
#include "interface/interface_constants_inline.h"
#include "rasterizer/rasterizer.h"

extern "C" bool port_d3d_get_scissor(D3DDevice *device, rectangle2d *rect);

// CUI projects around the window center with the authoring scale calculated
// for the current render target. A split-screen window can be narrower than
// that canvas. Only the unused horizontal wings need a scissor.
struct port_cui_canvas
{
    float scale, width, height, left, top;

    explicit port_cui_canvas(const rectangle2d &window)
    {
        scale = interface_get_authoring_to_target_dimensions_scaling().i;
        const point2d dimensions = k_authored_ui_dimensions[interface_get_closest_authored_ui_aspect_ratio()];
        width = dimensions.x * scale;
        height = dimensions.y * scale;
        left = (window.x1 - window.x0 - width) * 0.5f;
        top = (window.y1 - window.y0 - height) * 0.5f;
    }
};

class port_cui_widget_scissor
{
public:
    port_cui_widget_scissor(const rectangle2d &window, const port_cui_canvas &canvas, bool full_bleed = false)
    {
        const int inset = (int)(canvas.left + 0.5f);
        active = inset > 0 && !full_bleed;
        if (!active) return;

        enabled = port_d3d_get_scissor(c_rasterizer::get_device(), &previous);
        rectangle2d clip = enabled ? previous : window;
        if (clip.x0 < window.x0 + inset) clip.x0 = (short)(window.x0 + inset);
        if (clip.x1 > window.x1 - inset) clip.x1 = (short)(window.x1 - inset);
        if (clip.x1 < clip.x0) clip.x1 = clip.x0;
        c_rasterizer::set_scissor_rect(&clip);
    }

    ~port_cui_widget_scissor()
    {
        if (active) {
            c_rasterizer::set_scissor_rect(&previous);
            if (!enabled) c_rasterizer::set_scissor_rect(NULL);
        }
    }

private:
    rectangle2d previous;
    bool active, enabled;
};
