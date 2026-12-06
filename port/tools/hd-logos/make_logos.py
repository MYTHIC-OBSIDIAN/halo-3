"""Makes the main menu's HD logos (port/data/logos/*.png), drawn while HD Text is on in place of the menu's
ui\\halox\\main_menu\\halo3_logo_ui and ui\\halox\\main_menu\\bungielogo (port/probe/extra/hd_assets.cpp).

    python3 -I make_logos.py <hd halo3 logo> <hd bungie logo> <retail halo3_logo_ui> <retail bungielogo> <out dir>

The HD artwork is the high-resolution logos of the upstream port's v0.9.5 build (2048x256 Halo 3, 992x384 Bungie,
both PNGs in its halo3.exe), made for the 2007 menu (512x64 and 123x47 logos): halo3_logo_ui.png and bungielogo.png
are those. The retail images are Mythic's menu map's own bitmaps (Disc 2's, 12065), decoded to RGBA PNGs: its Halo 3
logo is 512x105 with MYTHIC under HALO 3. So that turning HD Text on in that menu changes the sharpness and nothing
else, its versions (*_mythic.png) are:

- halo3_logo_ui (2048x420, four times the retail one): the upstream HALO 3 where the retail one has it, and MYTHIC
  redrawn at four times its size from the retail image's own lettering (upscaled, its edges sharpened back to a
  pixel), in its flat colour and opacity.
- bungielogo (990x374, eleven times the retail 90x34): the upstream shapes placed where the retail logo has them,
  in the retail colours and opacity (the swoosh, letters and dot are white-grey, grey and blue at 20% opacity; the
  upstream image is bluer and about twice as bright).

Each is saved stretched to power-of-two sides (2048x512 and 1024x512; the 2007 ones 2048x256 and 1024x512): the menu draws a bitmap's texture over the
bitmap's own rectangle, so the stretch cancels out, and the Xenos lays out a mip chain from power-of-two sizes (the
game makes the logos' mips, hd_assets.cpp).
"""
import sys, os
import numpy as np
from PIL import Image


def rgba(path):
    return np.asarray(Image.open(path).convert('RGBA')).astype(np.float64) / 255.0


def to_image(a):
    return Image.fromarray(np.clip(np.round(a * 255.0), 0, 255).astype(np.uint8), 'RGBA')


def sharpen_upscale(coverage, factor):
    """coverage (0..1) at `factor` times its size: bicubic at twice that, edges made crisp (a steep ramp around one
    half), then halved by averaging, so edges keep about one output pixel of antialiasing"""
    h, w = coverage.shape
    big = Image.fromarray(coverage.astype(np.float32), 'F')
    big = np.asarray(big.resize((w * factor * 2, h * factor * 2), Image.BICUBIC)).astype(np.float64)
    big = np.clip((big - 0.5) * 6.0 + 0.5, 0.0, 1.0)
    out = big.reshape(h * factor, 2, w * factor, 2).mean(axis=(1, 3))
    return out


def halo3_logo(hd_path, retail_path):
    hd = Image.open(hd_path).convert('RGBA')
    retail = rgba(retail_path)
    assert retail.shape[:2] == (105, 512), retail.shape
    k = 4
    canvas = np.zeros((105 * k, 512 * k, 4))
    # MYTHIC: rows 66 and on of the retail image, one flat colour; its alpha (about 0.8 at the letters' cores) as the
    # letters' coverage times that opacity
    text = retail[66:, :, :]
    core = text[..., 3] >= text[..., 3].max() - 8.0 / 255
    colour = text[core][:, :3].mean(axis=0)
    opacity = float(np.median(text[core][:, 3]))
    coverage = np.clip(text[..., 3] / opacity, 0.0, 1.0)
    coverage[:, :256] = 0.0                     # MYTHIC only (it starts at x 312)
    up = sharpen_upscale(coverage, k)
    y0 = 66 * k
    canvas[y0:y0 + up.shape[0], :, :3] = colour
    canvas[y0:y0 + up.shape[0], :, 3] = up * opacity
    out = to_image(canvas)
    # HALO 3: the upstream image where the retail logo has it (best match of its alpha, at 4x: 2 right, 1 up)
    out.alpha_composite(hd, (2, 0), (0, 1))
    return out


def bungie_logo(hd_path, retail_path):
    hd = Image.open(hd_path).convert('RGBA')
    retail = rgba(retail_path)
    assert retail.shape[:2] == (34, 90), retail.shape
    k = 11
    # placed as the retail logo has it (best match of its alpha): 99.25% wide, 98.25% high, 2 pixels right
    w, h = int(round(hd.size[0] * 0.9925)), int(round(hd.size[1] * 0.9825))
    placed = Image.new('RGBA', (90 * k, 34 * k))
    placed.alpha_composite(hd.resize((w, h), Image.BICUBIC), (2, 0))
    a = np.asarray(placed).astype(np.float64) / 255.0
    # its three colours (swoosh, letters, dot) and opacity, and the retail ones
    up_colours = np.array([[0.38, 0.43, 0.50], [0.57, 0.62, 0.68], [0.04, 0.49, 0.76]])
    up_opacity = 0.478
    ret_colours = np.array([[0.48, 0.51, 0.51], [0.80, 0.82, 0.82], [0.01, 0.63, 0.89]])
    ret_opacity = float(np.percentile(retail[..., 3], 99))
    # each pixel's colour as a blend of the three (least squares, weights summing to one), then the retail blend
    m = np.vstack([up_colours.T, np.ones(3)])
    rhs = np.concatenate([a[..., :3].reshape(-1, 3).T, np.ones((1, a.shape[0] * a.shape[1]))])
    weights = np.linalg.lstsq(m, rhs, rcond=None)[0].T
    weights = np.clip(weights, 0.0, 1.0)
    weights /= np.maximum(weights.sum(axis=1, keepdims=True), 1e-6)
    out = np.zeros_like(a)
    out[..., :3] = (weights @ ret_colours).reshape(a.shape[0], a.shape[1], 3)
    out[..., 3] = np.clip(a[..., 3] / up_opacity, 0.0, 1.0) * ret_opacity
    return to_image(out)


def main():
    hd_halo3, hd_bungie, retail_halo3, retail_bungie, out_dir = sys.argv[1:6]
    os.makedirs(out_dir, exist_ok=True)
    halo3_logo(hd_halo3, retail_halo3).resize((2048, 512), Image.LANCZOS).save(
        os.path.join(out_dir, 'halo3_logo_ui_mythic.png'), optimize=True)
    bungie_logo(hd_bungie, retail_bungie).resize((1024, 512), Image.LANCZOS).save(
        os.path.join(out_dir, 'bungielogo_mythic.png'), optimize=True)
    # the 2007 menu's (512x64 and 123x47): the upstream logos, made for that menu, as they are
    Image.open(hd_halo3).convert('RGBA').resize((2048, 256), Image.LANCZOS).save(
        os.path.join(out_dir, 'halo3_logo_ui.png'), optimize=True)
    Image.open(hd_bungie).convert('RGBA').resize((1024, 512), Image.LANCZOS).save(
        os.path.join(out_dir, 'bungielogo.png'), optimize=True)


if __name__ == '__main__':
    main()
