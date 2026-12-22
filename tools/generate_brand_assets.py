#!/usr/bin/env python3
"""
Generate original Shelf Life brand identity assets using PyCairo + Pillow 4x supersampling.
Outputs:
  - assets/branding/logo_wordmark.png       (1200x520, transparent)
  - assets/branding/icon_512.png            (512x512, rounded-ready full bleed)
  - assets/branding/icon.png                (256x256, Godot project icon)
  - assets/branding/icon_foreground_432.png (432x432, Android adaptive foreground)
  - assets/branding/icon_background_432.png (432x432, Android adaptive background)
  - assets/branding/boot_splash.png         (1080x1920, portrait mobile splash)
  - assets/branding/github_banner.png       (1280x640, GitHub README & social card)
"""
import math
import os
import cairo
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "branding")
FONT_DISPLAY = os.path.join(ROOT, "assets", "fonts", "Fredoka.ttf")
FONT_BODY = os.path.join(ROOT, "assets", "fonts", "PlusJakartaSans.ttf")

# Palette ("Sunlit Bodega to Supercenter")
def hex_rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)

def hex_rgba(h, a=1.0):
    r, g, b = hex_rgb(h)
    return (r, g, b, a)

PAPER_CREAM = "#FAF4E8"
LINEN_WARM = "#EFE5D2"
SAND_SOFT = "#E3D4BC"
ESPRESSO_INK = "#261E1B"
UMBER_MUTED = "#6E5D53"
AWNING_TERRACOTTA = "#D95338"
TERRACOTTA_DARK = "#B03B24"
FRESH_LEAF = "#3B8C52"
LEAF_LIGHT = "#5EB472"
MUSTARD_TAG = "#E8A825"
MUSTARD_DARK = "#C48612"
DAIRY_COBALT = "#2E6F9E"
WOOD_TOP = "#C49563"
WOOD_FRONT = "#9B6E41"
WOOD_SIDE = "#7D5631"
WINDOW_GLOW = "#FFE6A8"
WINDOW_WARM = "#FFD175"
PLUM_SPECIAL = "#7D4E85"


def rounded_rect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def draw_iso_box(ctx, cx, cy, wx, wy, h, top_c, left_c, right_c, ink_w=3.0):
    """Draw an isometric box with top center at (cx, cy - h), base front corner at (cx, cy)."""
    # Base points: front (cx, cy), left (cx-wx, cy-wy), right (cx+wx, cy-wy), back (cx, cy-2*wy)
    fx, fy = cx, cy
    lx, ly = cx - wx, cy - wy
    rx, ry = cx + wx, cy - wy
    bx, by = cx, cy - 2 * wy

    # Left face
    ctx.new_path()
    ctx.move_to(fx, fy)
    ctx.line_to(lx, ly)
    ctx.line_to(lx, ly - h)
    ctx.line_to(fx, fy - h)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(left_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(ink_w)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.stroke()

    # Right face
    ctx.new_path()
    ctx.move_to(fx, fy)
    ctx.line_to(rx, ry)
    ctx.line_to(rx, ry - h)
    ctx.line_to(fx, fy - h)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(right_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()

    # Top face
    ctx.new_path()
    ctx.move_to(fx, fy - h)
    ctx.line_to(lx, ly - h)
    ctx.line_to(bx, by - h)
    ctx.line_to(rx, ry - h)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(top_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()


def draw_awning_strip(ctx, x, y, w, h, stripes=9, ink_w=5.0, scallop_r=None):
    """Draw a striped terracotta-and-cream shop awning with scalloped overhang."""
    stripe_w = w / float(stripes)
    if scallop_r is None:
        scallop_r = stripe_w * 0.5
    top_inset = w * 0.035

    # Under shadow
    ctx.save()
    ctx.new_path()
    ctx.move_to(x - 2, y + h + 8)
    for i in range(stripes):
        sx = x + i * stripe_w
        ctx.arc(sx + stripe_w * 0.5, y + h + 6, scallop_r, math.pi, 0)
    ctx.line_to(x + w + 2, y + h + 2)
    ctx.line_to(x - 2, y + h + 2)
    ctx.close_path()
    ctx.set_source_rgba(*hex_rgba(ESPRESSO_INK, 0.22))
    ctx.fill()
    ctx.restore()

    for i in range(stripes):
        x0_top = x + top_inset + i * ((w - 2 * top_inset) / stripes)
        x1_top = x + top_inset + (i + 1) * ((w - 2 * top_inset) / stripes)
        x0_bot = x + i * stripe_w
        x1_bot = x + (i + 1) * stripe_w
        is_red = (i % 2 == 0)
        fill = AWNING_TERRACOTTA if is_red else PAPER_CREAM
        shade = TERRACOTTA_DARK if is_red else LINEN_WARM

        # Sloped roof panel
        ctx.new_path()
        ctx.move_to(x0_top, y)
        ctx.line_to(x1_top, y)
        ctx.line_to(x1_bot, y + h * 0.72)
        ctx.line_to(x0_bot, y + h * 0.72)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(fill))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(ink_w)
        ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        ctx.stroke()

        # Subtle top highlight band
        if is_red:
            ctx.new_path()
            ctx.move_to(x0_top + 4, y + 6)
            ctx.line_to(x1_top - 4, y + 6)
            ctx.line_to(x1_top - 3, y + 18)
            ctx.line_to(x0_top + 3, y + 18)
            ctx.close_path()
            ctx.set_source_rgba(1, 1, 1, 0.16)
            ctx.fill()

        # Front vertical valance + scallop
        ctx.new_path()
        ctx.move_to(x0_bot, y + h * 0.72)
        ctx.line_to(x1_bot, y + h * 0.72)
        ctx.line_to(x1_bot, y + h)
        ctx.arc(x0_bot + stripe_w * 0.5, y + h, stripe_w * 0.5, 0, math.pi)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(shade))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(ink_w)
        ctx.stroke()


def draw_mini_groceries(ctx, shelf_y, center_x, scale=1.0):
    """Draw handcrafted miniature groceries resting on the wooden shelf ledge."""
    s = scale
    # 1. Cereal Box (Mustard + Cream label)
    draw_iso_box(ctx, center_x - 210 * s, shelf_y, 26 * s, 11 * s, 74 * s,
                 "#F4C554", MUSTARD_TAG, MUSTARD_DARK, ink_w=4.0 * s)
    # Mini sun emblem on cereal box front
    ctx.set_source_rgb(*hex_rgb(AWNING_TERRACOTTA))
    ctx.arc(center_x - 223 * s, shelf_y - 44 * s, 7 * s, 0, 2 * math.pi)
    ctx.fill()
    ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
    rounded_rect(ctx, center_x - 231 * s, shelf_y - 31 * s, 16 * s, 10 * s, 2 * s)
    ctx.fill()

    # 2. Milk Carton (Dairy Cobalt & Cream with gable top)
    mx, my = center_x - 115 * s, shelf_y + 4 * s
    draw_iso_box(ctx, mx, my, 20 * s, 10 * s, 50 * s,
                 PAPER_CREAM, PAPER_CREAM, LINEN_WARM, ink_w=4.0 * s)
    # Blue band on milk carton
    ctx.new_path()
    ctx.move_to(mx, my - 10 * s)
    ctx.line_to(mx - 20 * s, my - 20 * s)
    ctx.line_to(mx - 20 * s, my - 38 * s)
    ctx.line_to(mx, my - 28 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(DAIRY_COBALT))
    ctx.fill()
    ctx.new_path()
    ctx.move_to(mx, my - 10 * s)
    ctx.line_to(mx + 20 * s, my - 20 * s)
    ctx.line_to(mx + 20 * s, my - 38 * s)
    ctx.line_to(mx, my - 28 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb("#22567C"))
    ctx.fill()
    # Gable roof top
    ctx.new_path()
    ctx.move_to(mx - 20 * s, my - 60 * s)
    ctx.line_to(mx, my - 50 * s)
    ctx.line_to(mx, my - 69 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(DAIRY_COBALT))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3.8 * s)
    ctx.stroke()
    ctx.new_path()
    ctx.move_to(mx + 20 * s, my - 60 * s)
    ctx.line_to(mx, my - 50 * s)
    ctx.line_to(mx, my - 69 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb("#22567C"))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()
    ctx.new_path()
    ctx.move_to(mx, my - 69 * s)
    ctx.line_to(mx - 12 * s, my - 76 * s)
    ctx.line_to(mx + 8 * s, my - 83 * s)
    ctx.line_to(mx + 20 * s, my - 60 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()

    # 3. Crusty Baguette & Paper Bakery Bag
    bx, by = center_x + 12 * s, shelf_y + 2 * s
    ctx.save()
    ctx.translate(bx, by - 28 * s)
    ctx.rotate(-0.34)
    rounded_rect(ctx, -46 * s, -15 * s, 92 * s, 30 * s, 15 * s)
    ctx.set_source_rgb(*hex_rgb("#D9943B"))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(4.0 * s)
    ctx.stroke()
    # Score marks
    ctx.set_source_rgb(*hex_rgb("#F4D292"))
    ctx.set_line_width(4.0 * s)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    for k in (-24, -4, 16):
        ctx.move_to(k * s, -8 * s)
        ctx.line_to((k + 9) * s, 7 * s)
        ctx.stroke()
    ctx.restore()

    # 4. Crisp Red Apple with leaf
    ax, ay = center_x + 115 * s, shelf_y - 18 * s
    ctx.set_source_rgb(*hex_rgb(AWNING_TERRACOTTA))
    ctx.arc(ax, ay, 22 * s, 0, 2 * math.pi)
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(4.0 * s)
    ctx.stroke()
    # Shine
    ctx.set_source_rgba(1, 1, 1, 0.45)
    ctx.arc(ax - 7 * s, ay - 7 * s, 6 * s, 0, 2 * math.pi)
    ctx.fill()
    # Stem
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(4.0 * s)
    ctx.move_to(ax, ay - 21 * s)
    ctx.curve_to(ax + 2 * s, ay - 30 * s, ax + 6 * s, ay - 33 * s, ax + 8 * s, ay - 34 * s)
    ctx.stroke()
    # Leaf
    ctx.new_path()
    ctx.move_to(ax + 2 * s, ay - 25 * s)
    ctx.curve_to(ax + 14 * s, ay - 36 * s, ax + 26 * s, ay - 28 * s, ax + 20 * s, ay - 19 * s)
    ctx.curve_to(ax + 12 * s, ay - 16 * s, ax + 5 * s, ay - 20 * s, ax + 2 * s, ay - 25 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(FRESH_LEAF))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3.0 * s)
    ctx.stroke()

    # 5. Terracotta Herb Pot with Leafy Sprout
    px, py = center_x + 215 * s, shelf_y + 2 * s
    # Leaves
    for ang, dist, r in [(-0.7, 46, 13), (0.0, 52, 14), (0.7, 44, 12), (-0.35, 36, 12), (0.35, 36, 12)]:
        lx = px + math.sin(ang) * dist * 0.55 * s
        ly = py - 24 * s - math.cos(ang) * dist * 0.65 * s
        ctx.set_source_rgb(*hex_rgb(FRESH_LEAF if ang <= 0 else LEAF_LIGHT))
        ctx.arc(lx, ly, r * s, 0, 2 * math.pi)
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(3.6 * s)
        ctx.stroke()
    # Pot body
    ctx.new_path()
    ctx.move_to(px - 22 * s, py - 32 * s)
    ctx.line_to(px + 22 * s, py - 32 * s)
    ctx.line_to(px + 16 * s, py)
    ctx.line_to(px - 16 * s, py)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb("#C96B4B"))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(4.0 * s)
    ctx.stroke()
    # Pot rim
    rounded_rect(ctx, px - 25 * s, py - 39 * s, 50 * s, 11 * s, 4 * s)
    ctx.set_source_rgb(*hex_rgb("#DF7F5E"))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()


def load_font(path, size, variation="Bold"):
    font = ImageFont.truetype(path, size=size)
    try:
        axes = font.get_variation_axes()
        vals = []
        for ax in axes:
            name = ax["name"].decode("utf-8") if isinstance(ax["name"], bytes) else str(ax["name"])
            if name.lower() == "weight":
                if variation == "Bold":
                    vals.append(min(ax["maximum"], 700))
                elif variation == "SemiBold":
                    vals.append(min(ax["maximum"], 600))
                else:
                    vals.append(ax["default"])
            elif name.lower() == "width":
                vals.append(105 if variation == "Bold" else 100)
            else:
                vals.append(ax["default"])
        font.set_variation_by_axes(vals)
    except Exception:
        pass
    return font


def cairo_surface_to_pil(surface):
    w = surface.get_width()
    h = surface.get_height()
    buf = surface.get_data()
    return Image.frombuffer("RGBA", (w, h), buf, "raw", "BGRA", 0, 1).copy()


def generate_logo_wordmark():
    """Create the Shelf Life emblem logo at 2x resolution then downsample cleanly."""
    W, H = 2400, 1040
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(surf)

    # Outer tag plaque (angled subtle corners + warm cream fill + thick espresso ink)
    px, py, pw, ph = 180, 178, 2040, 560
    # Drop shadow
    rounded_rect(ctx, px + 18, py + 24, pw, ph, 58)
    ctx.set_source_rgba(*hex_rgba(ESPRESSO_INK, 0.25))
    ctx.fill()

    # Main cream tag body
    rounded_rect(ctx, px, py, pw, ph, 58)
    ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(18)
    ctx.stroke()

    # Inner dashed stitching border (tactile retail label detail)
    rounded_rect(ctx, px + 34, py + 34, pw - 68, ph - 68, 36)
    ctx.set_source_rgb(*hex_rgb(SAND_SOFT))
    ctx.set_line_width(7)
    ctx.set_dash([20, 16])
    ctx.stroke()
    ctx.set_dash([])

    # Hanging brass grommet tag dot at bottom corners
    for gx in (px + 92, px + pw - 92):
        gy = py + ph - 92
        ctx.set_source_rgb(*hex_rgb(MUSTARD_TAG))
        ctx.arc(gx, gy, 24, 0, 2 * math.pi)
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(6)
        ctx.stroke()
        ctx.set_source_rgb(*hex_rgb(LINEN_WARM))
        ctx.arc(gx, gy, 10, 0, 2 * math.pi)
        ctx.fill()

    # Striped Awning crowning the top of the plaque
    draw_awning_strip(ctx, 130, 72, 2140, 175, stripes=11, ink_w=12.0, scallop_r=97.0)

    # Wooden Shelf Ledge under the plaque with groceries completely unobstructed
    sx, sy, sw, sh = 300, 882, 1800, 48
    # Shelf shadow
    rounded_rect(ctx, sx + 12, sy + 20, sw, sh + 16, 16)
    ctx.set_source_rgba(*hex_rgba(ESPRESSO_INK, 0.22))
    ctx.fill()
    # Wooden ledge front & top
    rounded_rect(ctx, sx, sy, sw, sh + 18, 12)
    ctx.set_source_rgb(*hex_rgb(WOOD_FRONT))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(10)
    ctx.stroke()
    rounded_rect(ctx, sx, sy, sw, 26, 8)
    ctx.set_source_rgb(*hex_rgb(WOOD_TOP))
    ctx.fill()
    # Shelf brackets
    for bx in (sx + 210, sx + sw - 260):
        ctx.new_path()
        ctx.move_to(bx, sy + sh + 18)
        ctx.line_to(bx + 50, sy + sh + 18)
        ctx.line_to(bx + 18, sy + sh + 76)
        ctx.line_to(bx, sy + sh + 76)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(WOOD_SIDE))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(9)
        ctx.stroke()

    # Mini groceries perched cleanly on wooden shelf ledge below the plaque
    draw_mini_groceries(ctx, sy + 12, W / 2.0, scale=1.95)

    # Composite crisp Fredoka wordmark with extruded 3D drop shadow using Pillow
    img = cairo_surface_to_pil(surf)
    draw = ImageDraw.Draw(img)

    title_font = load_font(FONT_DISPLAY, 290, "Bold")
    sub_font = load_font(FONT_BODY, 50, "Bold")
    text = "SHELF LIFE"

    bbox = draw.textbbox((0, 0), text, font=title_font)
    tw = bbox[2] - bbox[0]
    tx = (W - tw) // 2 - bbox[0]
    ty = 316 - bbox[1]

    # Deep espresso 3D extrusion
    for off in range(22, 0, -2):
        col = ESPRESSO_INK if off > 12 else TERRACOTTA_DARK
        draw.text((tx + off * 0.55, ty + off), text, font=title_font, fill=col,
                  stroke_width=14, stroke_fill=ESPRESSO_INK)
    # Main letter fill in bold Awning Terracotta with cream rim + ink stroke
    draw.text((tx, ty), text, font=title_font, fill=AWNING_TERRACOTTA,
              stroke_width=13, stroke_fill=ESPRESSO_INK)
    draw.text((tx, ty - 3), text, font=title_font, fill="#FFF4E1", stroke_width=0)
    draw.text((tx, ty + 7), text, font=title_font, fill=AWNING_TERRACOTTA, stroke_width=0)

    # Crisp green ribbon sitting neatly INSIDE the plaque well above the groceries
    sub = "CORNER STORE TO SUPERCENTER"
    sb = draw.textbbox((0, 0), sub, font=sub_font)
    stw = sb[2] - sb[0]
    sth = sb[3] - sb[1]
    pad_x, pad_y = 48, 16
    rx0 = (W - stw) // 2 - pad_x
    ry0 = 594
    rx1 = (W + stw) // 2 + pad_x
    ry1 = ry0 + sth + pad_y * 2
    draw.rounded_rectangle([rx0, ry0, rx1, ry1], radius=34, fill=FRESH_LEAF,
                           outline=ESPRESSO_INK, width=8)
    draw.text(((W - stw) // 2 - sb[0], ry0 + pad_y - sb[1]), sub, font=sub_font, fill=PAPER_CREAM)

    final = img.resize((1200, 520), Image.Resampling.LANCZOS)
    final.save(os.path.join(OUT, "logo_wordmark.png"))
    print("Saved logo_wordmark.png")


def draw_icon_storefront(ctx, size, include_bg=True):
    """Draw the iconic isometric sunlit corner storefront for app icon."""
    s = size / 1024.0
    if include_bg:
        # Warm golden sunlit background with subtle diagonal linen stripes
        ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
        ctx.rectangle(0, 0, size, size)
        ctx.fill()
        # Soft radial warmth circle
        pat = cairo.RadialGradient(size * 0.5, size * 0.42, size * 0.08,
                                   size * 0.5, size * 0.48, size * 0.68)
        pat.add_color_stop_rgba(0, *hex_rgba("#FFF9EE", 1.0))
        pat.add_color_stop_rgba(1, *hex_rgba(SAND_SOFT, 1.0))
        ctx.set_source(pat)
        ctx.rectangle(0, 0, size, size)
        ctx.fill()
        # Subtle warm circular badge ground
        ctx.set_source_rgb(*hex_rgb(FRESH_LEAF))
        ctx.arc(size * 0.5, size * 0.54, size * 0.37, 0, 2 * math.pi)
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(14 * s)
        ctx.stroke()

    cx, cy = size * 0.5, size * 0.77
    ink = 13 * s

    # Sidewalk diamond base
    draw_iso_box(ctx, cx, cy + 32 * s, 305 * s, 148 * s, 36 * s,
                 "#EAE2D3", "#CFC3B0", "#B9AB95", ink_w=ink)

    # Main store building body
    draw_iso_box(ctx, cx, cy - 8 * s, 232 * s, 114 * s, 285 * s,
                 LINEN_WARM, PAPER_CREAM, "#E6D9C3", ink_w=ink)

    # Roof parapet trim
    draw_iso_box(ctx, cx, cy - 285 * s, 244 * s, 120 * s, 38 * s,
                 PAPER_CREAM, SAND_SOFT, "#CFC0A6", ink_w=ink)

    # Left face: warm glowing front display window + wooden door
    # Door
    ctx.new_path()
    ctx.move_to(cx - 46 * s, cy - 30 * s)
    ctx.line_to(cx - 114 * s, cy - 64 * s)
    ctx.line_to(cx - 114 * s, cy - 204 * s)
    ctx.line_to(cx - 46 * s, cy - 170 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(WOOD_FRONT))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(10 * s)
    ctx.stroke()
    # Door window pane
    ctx.new_path()
    ctx.move_to(cx - 56 * s, cy - 102 * s)
    ctx.line_to(cx - 104 * s, cy - 126 * s)
    ctx.line_to(cx - 104 * s, cy - 188 * s)
    ctx.line_to(cx - 56 * s, cy - 164 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(WINDOW_GLOW))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(7 * s)
    ctx.stroke()

    # Left shop window
    ctx.new_path()
    ctx.move_to(cx - 134 * s, cy - 92 * s)
    ctx.line_to(cx - 208 * s, cy - 128 * s)
    ctx.line_to(cx - 208 * s, cy - 242 * s)
    ctx.line_to(cx - 134 * s, cy - 206 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(WINDOW_GLOW))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(9 * s)
    ctx.stroke()

    # Colorful tiny stocked merchandise inside left window
    for row_off, col in [(18, AWNING_TERRACOTTA), (48, FRESH_LEAF), (78, MUSTARD_TAG)]:
        ctx.new_path()
        ctx.move_to(cx - 142 * s, cy - (96 + row_off) * s)
        ctx.line_to(cx - 199 * s, cy - (124 + row_off) * s)
        ctx.line_to(cx - 199 * s, cy - (142 + row_off) * s)
        ctx.line_to(cx - 142 * s, cy - (114 + row_off) * s)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(col))
        ctx.fill()

    # Right face: big bright supermarket window with stocked shelves
    ctx.new_path()
    ctx.move_to(cx + 26 * s, cy - 58 * s)
    ctx.line_to(cx + 206 * s, cy - 146 * s)
    ctx.line_to(cx + 206 * s, cy - 266 * s)
    ctx.line_to(cx + 26 * s, cy - 178 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(WINDOW_WARM))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(10 * s)
    ctx.stroke()
    # Shelves inside right window
    for row_off, col in [(22, DAIRY_COBALT), (56, AWNING_TERRACOTTA), (90, FRESH_LEAF)]:
        ctx.new_path()
        ctx.move_to(cx + 38 * s, cy - (66 + row_off) * s)
        ctx.line_to(cx + 192 * s, cy - (142 + row_off) * s)
        ctx.line_to(cx + 192 * s, cy - (162 + row_off) * s)
        ctx.line_to(cx + 38 * s, cy - (86 + row_off) * s)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(col))
        ctx.fill()

    # Isometric striped terracotta & cream awning wrapping front-left facade
    n_stripes = 7
    p0x, p0y = cx, cy - 196 * s
    p1x, p1y = cx - 238 * s, cy - 313 * s
    ox, oy = -70 * s, 38 * s  # awning overhang down-left
    for i in range(n_stripes):
        t0 = i / n_stripes
        t1 = (i + 1) / n_stripes
        ax0 = p0x + (p1x - p0x) * t0
        ay0 = p0y + (p1y - p0y) * t0
        ax1 = p0x + (p1x - p0x) * t1
        ay1 = p0y + (p1y - p0y) * t1
        col = AWNING_TERRACOTTA if i % 2 == 0 else PAPER_CREAM
        shade = TERRACOTTA_DARK if i % 2 == 0 else LINEN_WARM

        ctx.new_path()
        ctx.move_to(ax0, ay0)
        ctx.line_to(ax1, ay1)
        ctx.line_to(ax1 + ox, ay1 + oy)
        ctx.line_to(ax0 + ox, ay0 + oy)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(col))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(8 * s)
        ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        ctx.stroke()

        # Front drip valance
        ctx.new_path()
        ctx.move_to(ax0 + ox, ay0 + oy)
        ctx.line_to(ax1 + ox, ay1 + oy)
        ctx.line_to(ax1 + ox, ay1 + oy + 26 * s)
        ctx.line_to(ax0 + ox, ay0 + oy + 26 * s)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(shade))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.stroke()

    # Right awning wrapping front-right facade
    r0x, r0y = cx, cy - 196 * s
    r1x, r1y = cx + 238 * s, cy - 313 * s
    rox, roy = 70 * s, 38 * s
    for i in range(n_stripes):
        t0 = i / n_stripes
        t1 = (i + 1) / n_stripes
        ax0 = r0x + (r1x - r0x) * t0
        ay0 = r0y + (r1y - r0y) * t0
        ax1 = r0x + (r1x - r0x) * t1
        ay1 = r0y + (r1y - r0y) * t1
        col = PAPER_CREAM if i % 2 == 0 else AWNING_TERRACOTTA
        shade = LINEN_WARM if i % 2 == 0 else TERRACOTTA_DARK
        ctx.new_path()
        ctx.move_to(ax0, ay0)
        ctx.line_to(ax1, ay1)
        ctx.line_to(ax1 + rox, ay1 + roy)
        ctx.line_to(ax0 + rox, ay0 + roy)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(col))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(8 * s)
        ctx.stroke()
        ctx.new_path()
        ctx.move_to(ax0 + rox, ay0 + roy)
        ctx.line_to(ax1 + rox, ay1 + roy)
        ctx.line_to(ax1 + rox, ay1 + roy + 26 * s)
        ctx.line_to(ax0 + rox, ay0 + roy + 26 * s)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(shade))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.stroke()

    # Roof golden sign plinth with stylized 3-bar shelf motif (matches Shelf Life brand!)
    draw_iso_box(ctx, cx, cy - 318 * s, 118 * s, 58 * s, 72 * s,
                 "#F6C95E", MUSTARD_TAG, MUSTARD_DARK, ink_w=10 * s)
    # Three crisp horizontal cream & terracotta shelves on left sign face
    for idx, bar_col in enumerate((AWNING_TERRACOTTA, FRESH_LEAF, PAPER_CREAM)):
        oy = (348 + idx * 17) * s
        ctx.new_path()
        ctx.move_to(cx - 18 * s, cy - oy)
        ctx.line_to(cx - 98 * s, cy - (oy + 39 * s))
        ctx.line_to(cx - 98 * s, cy - (oy + 51 * s))
        ctx.line_to(cx - 18 * s, cy - (oy + 12 * s))
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(bar_col))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.set_line_width(4.5 * s)
        ctx.stroke()

    # Brass doorknob on door
    ctx.set_source_rgb(*hex_rgb(MUSTARD_TAG))
    ctx.arc(cx - 58 * s, cy - 82 * s, 7 * s, 0, 2 * math.pi)
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3.5 * s)
    ctx.stroke()

    # Little potted sidewalk shrub at front corner
    px, py = cx - 228 * s, cy - 12 * s
    ctx.set_source_rgb(*hex_rgb(LEAF_LIGHT))
    ctx.arc(px, py - 44 * s, 26 * s, 0, 2 * math.pi)
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(8 * s)
    ctx.stroke()
    ctx.set_source_rgb(*hex_rgb(FRESH_LEAF))
    ctx.arc(px - 10 * s, py - 38 * s, 16 * s, 0, 2 * math.pi)
    ctx.fill()
    ctx.new_path()
    ctx.move_to(px - 18 * s, py - 24 * s)
    ctx.line_to(px + 18 * s, py - 24 * s)
    ctx.line_to(px + 12 * s, py + 2 * s)
    ctx.line_to(px - 12 * s, py + 2 * s)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb("#C96B4B"))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()


def generate_icons():
    # Legacy full 512 & 256
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, 1024, 1024)
    ctx = cairo.Context(surf)
    draw_icon_storefront(ctx, 1024, include_bg=True)
    img = cairo_surface_to_pil(surf)
    img.resize((512, 512), Image.Resampling.LANCZOS).save(os.path.join(OUT, "icon_512.png"))
    img.resize((256, 256), Image.Resampling.LANCZOS).save(os.path.join(OUT, "icon.png"))

    # Adaptive background 432x432
    bg = cairo.ImageSurface(cairo.FORMAT_ARGB32, 432, 432)
    bctx = cairo.Context(bg)
    pat = cairo.RadialGradient(216, 175, 25, 216, 216, 300)
    pat.add_color_stop_rgb(0, *hex_rgb("#FFF8E8"))
    pat.add_color_stop_rgb(1, *hex_rgb(SAND_SOFT))
    bctx.set_source(pat)
    bctx.rectangle(0, 0, 432, 432)
    bctx.fill()
    # Decorative subtle cream ring
    bctx.set_source_rgb(*hex_rgb(FRESH_LEAF))
    bctx.arc(216, 224, 142, 0, 2 * math.pi)
    bctx.fill_preserve()
    bctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    bctx.set_line_width(6)
    bctx.stroke()
    cairo_surface_to_pil(bg).save(os.path.join(OUT, "icon_background_432.png"))

    # Adaptive foreground 432x432 (centered inside safe zone ~66%)
    fg = cairo.ImageSurface(cairo.FORMAT_ARGB32, 864, 864)
    fctx = cairo.Context(fg)
    fctx.translate(112, 118)
    fctx.scale(0.625, 0.625)
    draw_icon_storefront(fctx, 1024, include_bg=False)
    cairo_surface_to_pil(fg).resize((432, 432), Image.Resampling.LANCZOS).save(
        os.path.join(OUT, "icon_foreground_432.png"))
    print("Saved icon_512.png, icon.png, adaptive foreground/background")


def draw_skyline_progression(ctx, w, base_y, scale=1.0):
    """Draw silhouettes of corner store -> market -> supermarket -> supercenter."""
    s = scale
    # Subtle ground horizon line
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(4 * s)
    ctx.move_to(0, base_y)
    ctx.line_to(w, base_y)
    ctx.stroke()

    col_fill = "#E2D2B8"
    col_hi = "#EBE0CC"
    # Tiny corner store (left)
    bx = w * 0.08
    rounded_rect(ctx, bx, base_y - 110 * s, 120 * s, 110 * s, 8 * s)
    ctx.set_source_rgb(*hex_rgb(col_fill))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3 * s)
    ctx.stroke()
    draw_awning_strip(ctx, bx - 8 * s, base_y - 96 * s, 136 * s, 26 * s, stripes=5, ink_w=2.5 * s)

    # Arrow dot
    ctx.set_source_rgb(*hex_rgb(AWNING_TERRACOTTA))
    ctx.arc(bx + 165 * s, base_y - 45 * s, 6 * s, 0, 2 * math.pi)
    ctx.fill()

    # Neighborhood market
    bx = w * 0.27
    rounded_rect(ctx, bx, base_y - 150 * s, 195 * s, 150 * s, 10 * s)
    ctx.set_source_rgb(*hex_rgb(col_hi))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3 * s)
    ctx.stroke()
    draw_awning_strip(ctx, bx - 8 * s, base_y - 122 * s, 211 * s, 28 * s, stripes=7, ink_w=2.5 * s)

    # Arrow dot
    ctx.set_source_rgb(*hex_rgb(FRESH_LEAF))
    ctx.arc(bx + 240 * s, base_y - 55 * s, 6 * s, 0, 2 * math.pi)
    ctx.fill()

    # Massive Supercenter (right)
    bx = w * 0.54
    rounded_rect(ctx, bx, base_y - 200 * s, 400 * s, 200 * s, 12 * s)
    ctx.set_source_rgb(*hex_rgb(col_fill))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(3.5 * s)
    ctx.stroke()
    # Skylight roof arches
    for k in range(3):
        ax = bx + (65 + k * 115) * s
        ctx.arc(ax + 38 * s, base_y - 200 * s, 38 * s, math.pi, 0)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb("#CFE2EE"))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
        ctx.stroke()
    # Supercenter glass entrance vestibule
    rounded_rect(ctx, bx + 145 * s, base_y - 105 * s, 110 * s, 105 * s, 8 * s)
    ctx.set_source_rgb(*hex_rgb(WINDOW_GLOW))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.stroke()
    draw_awning_strip(ctx, bx + 125 * s, base_y - 128 * s, 150 * s, 30 * s, stripes=5, ink_w=2.5 * s)


def generate_boot_splash():
    W, H = 1080, 1920
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(surf)

    # Warm cream background
    ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
    ctx.rectangle(0, 0, W, H)
    ctx.fill()

    # Subtle isometric floor tile diamond grid
    ctx.set_source_rgba(*hex_rgba(SAND_SOFT, 0.45))
    ctx.set_line_width(2)
    step_x, step_y = 128, 64
    for row in range(-2, H // step_y + 4):
        for col in range(-2, W // step_x + 4):
            cx = col * step_x + (step_x * 0.5 if row % 2 else 0)
            cy = row * step_y
            ctx.move_to(cx, cy - step_y * 0.5)
            ctx.line_to(cx + step_x * 0.5, cy)
            ctx.line_to(cx, cy + step_y * 0.5)
            ctx.line_to(cx - step_x * 0.5, cy)
            ctx.close_path()
            ctx.stroke()

    # Top architectural accent trim (leaves hero awning to the Shelf Life logo)
    ctx.set_source_rgb(*hex_rgb(AWNING_TERRACOTTA))
    ctx.rectangle(0, 0, W, 38)
    ctx.fill()
    ctx.set_source_rgb(*hex_rgb(MUSTARD_TAG))
    ctx.rectangle(0, 38, W, 10)
    ctx.fill()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.rectangle(0, 48, W, 6)
    ctx.fill()

    # Bottom skyline strip
    ctx.set_source_rgb(*hex_rgb(LINEN_WARM))
    ctx.rectangle(0, H - 300, W, 300)
    ctx.fill()
    draw_skyline_progression(ctx, W, H - 240, scale=0.95)

    img = cairo_surface_to_pil(surf)
    logo = Image.open(os.path.join(OUT, "logo_wordmark.png")).convert("RGBA")
    lw = 940
    lh = int(logo.height * lw / logo.width)
    logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)
    img.alpha_composite(logo, ((W - lw) // 2, 620))

    draw = ImageDraw.Draw(img)
    tag_font = load_font(FONT_BODY, 34, "SemiBold")
    tagline = "Build your store. One aisle at a time."
    bb = draw.textbbox((0, 0), tagline, font=tag_font)
    draw.text(((W - (bb[2] - bb[0])) // 2, 1100), tagline, font=tag_font, fill=UMBER_MUTED)

    img.save(os.path.join(OUT, "boot_splash.png"))
    print("Saved boot_splash.png")


def generate_github_banner():
    W, H = 1280, 640
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    ctx = cairo.Context(surf)

    ctx.set_source_rgb(*hex_rgb(PAPER_CREAM))
    ctx.rectangle(0, 0, W, H)
    ctx.fill()

    # Subtle isometric floor tile pattern
    ctx.set_source_rgba(*hex_rgba(SAND_SOFT, 0.5))
    ctx.set_line_width(2)
    step_x, step_y = 96, 48
    for row in range(-2, H // step_y + 4):
        for col in range(-2, W // step_x + 4):
            cx = col * step_x + (step_x * 0.5 if row % 2 else 0)
            cy = row * step_y
            ctx.move_to(cx, cy - step_y * 0.5)
            ctx.line_to(cx + step_x * 0.5, cy)
            ctx.line_to(cx, cy + step_y * 0.5)
            ctx.line_to(cx - step_x * 0.5, cy)
            ctx.close_path()
            ctx.stroke()

    # Framing awning along top
    draw_awning_strip(ctx, -16, -8, W + 32, 76, stripes=13, ink_w=5.0, scallop_r=50.5)

    # Bottom floor band
    ctx.set_source_rgb(*hex_rgb(LINEN_WARM))
    ctx.rectangle(0, H - 108, W, 108)
    ctx.fill()
    ctx.set_source_rgb(*hex_rgb(ESPRESSO_INK))
    ctx.set_line_width(5)
    ctx.move_to(0, H - 108)
    ctx.line_to(W, H - 108)
    ctx.stroke()

    img = cairo_surface_to_pil(surf)

    # Left: Logo wordmark
    logo = Image.open(os.path.join(OUT, "logo_wordmark.png")).convert("RGBA")
    lw = 760
    lh = int(logo.height * lw / logo.width)
    logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)
    img.alpha_composite(logo, (48, 128))

    # Right: Isometric Storefront icon hero
    icon_surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, 512, 512)
    ictx = cairo.Context(icon_surf)
    draw_icon_storefront(ictx, 512, include_bg=False)
    icon_img = cairo_surface_to_pil(icon_surf).resize((410, 410), Image.Resampling.LANCZOS)
    img.alpha_composite(icon_img, (830, 120))

    draw = ImageDraw.Draw(img)
    sub_font = load_font(FONT_BODY, 28, "Bold")
    meta = "Android Idle Supermarket Builder  •  Godot 4.6  •  Offline-First  •  Open Source"
    bb = draw.textbbox((0, 0), meta, font=sub_font)
    draw.text(((W - (bb[2] - bb[0])) // 2, H - 72), meta, font=sub_font, fill=UMBER_MUTED)

    img.save(os.path.join(OUT, "github_banner.png"))
    print("Saved github_banner.png")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    generate_logo_wordmark()
    generate_icons()
    generate_boot_splash()
    generate_github_banner()
