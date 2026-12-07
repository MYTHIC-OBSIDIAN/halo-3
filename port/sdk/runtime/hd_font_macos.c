#include "hd_font.h"
#include "port_config.h"
#include <CoreText/CoreText.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

// The rendering thread owns the font cache.
static CGFontRef faces[PORT_HD_FONT_FAMILY_COUNT];
static CTFontRef fonts[PORT_HD_FONT_FAMILY_COUNT];

PORT_MS_ABI int port_hd_font_available(void)
{
    const char *guide = getenv("HALO3_GUIDE_HD_TEXT");
    return port_config_hd_text() || (guide && strcmp(guide, "1") == 0);
}

static CTFontRef sized(e_port_hd_font_family family, uint32_t height)
{
    if ((unsigned)family >= PORT_HD_FONT_FAMILY_COUNT || !height || !port_hd_font_available()) return NULL;
    if (!faces[family]) {
        uint32_t length;
        const void *bytes = port_hd_font_data(family, &length);
        CGDataProviderRef data = CGDataProviderCreateWithData(NULL, bytes, length, NULL);
        if (!data) return NULL;
        faces[family] = CGFontCreateWithDataProvider(data);
        CGDataProviderRelease(data);
        if (!faces[family]) return NULL;
    }
    if (fonts[family] && CTFontGetSize(fonts[family]) != height) {
        CFRelease(fonts[family]);
        fonts[family] = NULL;
    }
    if (!fonts[family]) fonts[family] = CTFontCreateWithGraphicsFont(faces[family], height, NULL, NULL);
    return fonts[family];
}

PORT_MS_ABI int port_hd_font_metrics(e_port_hd_font_family family, uint32_t height, int32_t *asc,
                                     int32_t *desc, int32_t *line)
{
    CTFontRef font = sized(family, height);
    if (!font) return 0;
    *asc = ceil(CTFontGetAscent(font));
    *desc = -ceil(CTFontGetDescent(font));
    *line = ceil(CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font));
    return 1;
}

PORT_MS_ABI int port_hd_font_glyph(e_port_hd_font_family family, uint32_t height, uint32_t cp,
                                   s_port_hd_glyph *out, uint8_t *alpha, uint32_t capacity)
{
    CTFontRef font = sized(family, height);
    if (!font || !out || cp > 0x10ffff || (cp >= 0xd800 && cp <= 0xdfff)) return 0;
    UniChar chars[2] = {(UniChar)cp, 0};
    CGGlyph glyphs[2];
    CFIndex count = CFStringGetSurrogatePairForLongCharacter(cp, chars) ? 2 : 1;
    if (!CTFontGetGlyphsForCharacters(font, chars, glyphs, count) || !glyphs[0]) return 0;
    CGRect box = CGRectIntegral(CTFontGetBoundingRectsForGlyphs(font, kCTFontOrientationHorizontal, glyphs, NULL, 1));
    CGSize advance;
    CTFontGetAdvancesForGlyphs(font, kCTFontOrientationHorizontal, glyphs, &advance, 1);
    *out = (s_port_hd_glyph){box.size.width, box.size.height, box.origin.x, CGRectGetMaxY(box), lround(advance.width)};
    if (!out->width || !out->height) return 1;
    if (!alpha || (uint32_t)out->height > capacity / (uint32_t)out->width) return 0;
    memset(alpha, 0, out->width * out->height);
    CGContextRef context = CGBitmapContextCreate(alpha, out->width, out->height, 8, out->width, NULL, kCGImageAlphaOnly);
    if (!context) return 0;
    CGPoint point = {-box.origin.x, -box.origin.y};
    CGContextSetShouldAntialias(context, true);
    CTFontDrawGlyphs(font, glyphs, &point, 1, context);
    CGContextRelease(context);
    return 1;
}
