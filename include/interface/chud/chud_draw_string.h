#ifndef INTERFACE_CHUD_CHUD_DRAW_STRING_H
#define INTERFACE_CHUD_CHUD_DRAW_STRING_H
#include "text/draw_string_types.h"
#include "interface/chud/chud_navpoints.h"
struct s_widget_geometry;
class c_chud_draw_string : public c_draw_string
{
    friend bool chud_compute_text_geometry(chud_navpoints_widget_geometry *, const wchar_t *, long, unsigned char, float, const real_rectangle2d *);
public:
    c_chud_draw_string();
    virtual ~c_chud_draw_string() {}
    virtual bool predict_character(c_font_cache *, e_font_id, utf32);
    virtual bool precache_character(c_font_cache *, e_font_id, utf32, const s_font_character **);
#if !defined(_XBOX) || defined(__clang__)
    s_widget_geometry *chud_hd_geometry() { return m_geometry; }
    float chud_hd_scale() const { return m_scale; }
    const real_rectangle2d &chud_hd_clip() const { return m_clip; }
#endif
private:
    virtual void draw_character(c_font_cache *, e_font_id, utf32, unsigned long, unsigned long, float, float, float, float, float, float);
    s_widget_geometry *m_geometry;
    float m_scale;
    real_rectangle2d m_clip;
};
#if !defined(_XBOX) || defined(__clang__)
// PC: HD Text on the HUD: between begin and end, c_chud_draw_string::draw_character draws a character HD Text has in
// its atlas (and keeps the rest, in the font's glyph cache, aside); end puts those after and marks the split
// (s_widget_geometry::port_hd_magic). Returns false from begin when HD Text is off.
bool chud_hd_text_begin(long font);
void chud_hd_text_end(s_widget_geometry *geometry, long glyph_texture_handle);
#endif
#endif
