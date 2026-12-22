#!/usr/bin/env python3
"""
Generate original isometric 2.5D world sprites, UI icons, and 34 achievement badges
for Shelf Life using PyCairo vector geometry in the unified Sunlit Bodega palette.

Coordinate contract:
  TILE_W = 128, TILE_H = 64
  Floor tile sprites: 128x76  -> tile diamond center at (64, 38)
  Prop/wall/fixture sprites: 128x160 -> tile diamond center at (64, 124)
  Character sprites: 64x96 -> feet planted at (32, 84)
  Vehicle sprites: 192x144 -> centered at (96, 102)
"""
import json
import math
import os
import cairo
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_WORLD = os.path.join(ROOT, "assets", "world")
OUT_ICONS = os.path.join(ROOT, "assets", "icons")
OUT_ACH = os.path.join(ROOT, "assets", "icons", "achievements")

TILE_W = 128
TILE_H = 64

def hex_rgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)

def hex_rgba(h, a=1.0):
    r, g, b = hex_rgb(h)
    return (r, g, b, a)

def lighten(h, f=0.14):
    r, g, b = hex_rgb(h)
    return (min(1.0, r + (1 - r) * f), min(1.0, g + (1 - g) * f), min(1.0, b + (1 - b) * f))

def darken(h, f=0.18):
    r, g, b = hex_rgb(h)
    return (max(0.0, r * (1 - f)), max(0.0, g * (1 - f)), max(0.0, b * (1 - f)))

# Palette
INK = "#261E1B"
CREAM = "#FAF4E8"
LINEN = "#EFE5D2"
SAND = "#E3D4BC"
UMBER = "#6E5D53"
TERRA = "#D95338"
TERRA_D = "#A83821"
LEAF = "#3B8C52"
LEAF_L = "#62B576"
MUSTARD = "#E8A825"
COBALT = "#2E6F9E"
PLUM = "#7D4E85"
WOOD_T = "#C89A67"
WOOD_L = "#A57444"
WOOD_R = "#855A32"
STEEL_T = "#C5CFD6"
STEEL_L = "#9AA7B0"
STEEL_R = "#7A8791"
GLASS = "#BFE5F5"
GLASS_HI = "#E6F6FC"


def save_surf(surf, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    surf.write_to_png(path)


def new_ctx(w, h):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    ctx = cairo.Context(surf)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    return surf, ctx


def diamond(ctx, cx, cy, hw=64, hh=32):
    ctx.new_path()
    ctx.move_to(cx, cy - hh)
    ctx.line_to(cx + hw, cy)
    ctx.line_to(cx, cy + hh)
    ctx.line_to(cx - hw, cy)
    ctx.close_path()


def iso_box(ctx, cx, cy, lx, ly, rx, ry, h, top_c, left_c, right_c, ink_w=2.4):
    """
    Draw an isometric rectangular prism anchored at bottom front corner (cx, cy).
    Left edge goes (-lx, -ly), right edge goes (+rx, -ry).
    """
    fx, fy = cx, cy
    px_l, py_l = cx - lx, cy - ly
    px_r, py_r = cx + rx, cy - ry
    bx, by = cx - lx + rx, cy - ly - ry

    # Left face
    ctx.new_path()
    ctx.move_to(fx, fy)
    ctx.line_to(px_l, py_l)
    ctx.line_to(px_l, py_l - h)
    ctx.line_to(fx, fy - h)
    ctx.close_path()
    ctx.set_source_rgb(*(hex_rgb(left_c) if isinstance(left_c, str) else left_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.set_line_width(ink_w)
    ctx.stroke()

    # Right face
    ctx.new_path()
    ctx.move_to(fx, fy)
    ctx.line_to(px_r, py_r)
    ctx.line_to(px_r, py_r - h)
    ctx.line_to(fx, fy - h)
    ctx.close_path()
    ctx.set_source_rgb(*(hex_rgb(right_c) if isinstance(right_c, str) else right_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.stroke()

    # Top face
    ctx.new_path()
    ctx.move_to(fx, fy - h)
    ctx.line_to(px_l, py_l - h)
    ctx.line_to(bx, by - h)
    ctx.line_to(px_r, py_r - h)
    ctx.close_path()
    ctx.set_source_rgb(*(hex_rgb(top_c) if isinstance(top_c, str) else top_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.stroke()


def rounded_rect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


# ---------------------------------------------------------------------------
# 1. FLOOR & TERRAIN TILES (128x76, center at 64, 38)
# ---------------------------------------------------------------------------
def gen_floors():
    out = os.path.join(OUT_WORLD, "floors")
    os.makedirs(out, exist_ok=True)
    cx, cy = 64, 38

    def base_tile(name, fill, edge_c=None, lip=0, decor_fn=None):
        surf, ctx = new_ctx(128, 76)
        if lip > 0:
            # Draw subtle side lip for elevated sidewalk/floors
            ctx.new_path()
            ctx.move_to(cx - 64, cy)
            ctx.line_to(cx, cy + 32)
            ctx.line_to(cx, cy + 32 + lip)
            ctx.line_to(cx - 64, cy + lip)
            ctx.close_path()
            ctx.set_source_rgb(*darken(fill, 0.25))
            ctx.fill()
            ctx.new_path()
            ctx.move_to(cx + 64, cy)
            ctx.line_to(cx, cy + 32)
            ctx.line_to(cx, cy + 32 + lip)
            ctx.line_to(cx + 64, cy + lip)
            ctx.close_path()
            ctx.set_source_rgb(*darken(fill, 0.35))
            ctx.fill()
        diamond(ctx, cx, cy, 64, 32)
        ctx.set_source_rgb(*hex_rgb(fill))
        ctx.fill_preserve()
        if decor_fn:
            ctx.save()
            diamond(ctx, cx, cy, 63, 31.5)
            ctx.clip()
            decor_fn(ctx, cx, cy)
            ctx.restore()
        if edge_c:
            diamond(ctx, cx, cy, 64, 32)
            ctx.set_source_rgba(*hex_rgba(edge_c, 0.35))
            ctx.set_line_width(1.6)
            ctx.stroke()
        save_surf(surf, os.path.join(out, f"{name}.png"))

    def grass_unowned(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#76A65C", 0.55))
        for ox, oy in [(-24, -4), (16, 8), (-6, 15), (28, -10), (-34, 8)]:
            ctx.move_to(x + ox, y + oy)
            ctx.line_to(x + ox - 3, y + oy - 6)
            ctx.move_to(x + ox, y + oy)
            ctx.line_to(x + ox + 3, y + oy - 5)
            ctx.set_line_width(1.8)
            ctx.stroke()

    def grass_owned(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#A8CF78", 0.55))
        for ox, oy in [(-20, -6), (18, 6), (2, -14), (-14, 14)]:
            ctx.arc(x + ox, y + oy, 3.0, 0, 2 * math.pi)
            ctx.fill()

    def pine_planks(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#9E7749", 0.35))
        ctx.set_line_width(1.5)
        for t in (-0.5, 0.0, 0.5):
            ctx.move_to(x - 64 + (t + 0.5) * 64, y + (t + 0.5) * 32 - 32)
            ctx.line_to(x + (t + 0.5) * 64, y + (t + 0.5) * 32)
            ctx.stroke()

    def checker_vinyl(ctx, x, y):
        # 2x2 sub-diamond checkerboard
        for gx in (-0.5, 0.5):
            for gy in (-0.5, 0.5):
                if (gx > 0) == (gy > 0):
                    scx = x + (gx - gy) * 32
                    scy = y + (gx + gy) * 16
                    diamond(ctx, scx, scy, 32, 16)
                    ctx.set_source_rgb(*hex_rgb("#DFE7DC"))
                    ctx.fill()

    def terrazzo(ctx, x, y):
        pts = [(-22, -4, "#D95338"), (14, -9, "#2E6F9E"), (24, 5, "#E8A825"),
               (-12, 12, "#3B8C52"), (4, 3, "#C2B19B"), (-30, 6, "#E8A825"),
               (2, -15, "#D95338"), (30, -2, "#3B8C52")]
        for ox, oy, c in pts:
            ctx.set_source_rgba(*hex_rgba(c, 0.55))
            ctx.arc(x + ox, y + oy, 2.3, 0, 2 * math.pi)
            ctx.fill()

    def oak_parquet(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#8A5F34", 0.36))
        ctx.set_line_width(1.6)
        for off in (-24, -8, 8, 24):
            ctx.move_to(x + off - 32, y - 16)
            ctx.line_to(x + off + 32, y + 16)
            ctx.stroke()
        ctx.set_source_rgba(*hex_rgba("#F2D9B3", 0.25))
        ctx.move_to(x - 16, y)
        ctx.line_to(x + 16, y - 16)
        ctx.line_to(x + 32, y - 8)
        ctx.line_to(x, y + 8)
        ctx.close_path()
        ctx.fill()

    def slate_tile(ctx, x, y):
        diamond(ctx, x, y, 42, 21)
        ctx.set_source_rgba(*hex_rgba("#FFFFFF", 0.06))
        ctx.fill()
        ctx.set_source_rgba(*hex_rgba("#2B3036", 0.45))
        ctx.set_line_width(1.6)
        ctx.move_to(x - 32, y - 16)
        ctx.line_to(x + 32, y + 16)
        ctx.stroke()

    def marble_tile(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#D6CBB8", 0.55))
        ctx.set_line_width(1.8)
        ctx.move_to(x - 38, y + 2)
        ctx.curve_to(x - 10, y - 12, x + 6, y + 10, x + 36, y - 4)
        ctx.stroke()
        diamond(ctx, x, y, 56, 28)
        ctx.set_source_rgba(*hex_rgba("#E8A825", 0.22))
        ctx.set_line_width(1.5)
        ctx.stroke()

    def parking_lines(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#FAF4E8", 0.85))
        ctx.set_line_width(3.0)
        ctx.move_to(x - 44, y - 8)
        ctx.line_to(x + 8, y + 18)
        ctx.stroke()
        ctx.move_to(x - 8, y - 24)
        ctx.line_to(x + 44, y + 2)
        ctx.stroke()
        # Wheel stop bar
        ctx.set_source_rgb(*hex_rgb(MUSTARD))
        ctx.set_line_width(5.0)
        ctx.move_to(x - 10, y - 18)
        ctx.line_to(x + 14, y - 6)
        ctx.stroke()

    def crosswalk_stripes(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba(CREAM, 0.85))
        for k in range(-2, 3):
            ox, oy = k * 14, -k * 7
            ctx.move_to(x + ox - 18, y + oy - 9)
            ctx.line_to(x + ox + 18, y + oy + 9)
            ctx.set_line_width(6.5)
            ctx.stroke()

    def road_stripe(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba(MUSTARD, 0.85))
        ctx.set_line_width(3.5)
        ctx.move_to(x - 24, y - 12)
        ctx.line_to(x + 24, y + 12)
        ctx.stroke()

    def sidewalk_joints(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#A89C89", 0.45))
        ctx.set_line_width(1.5)
        ctx.move_to(x - 32, y - 16)
        ctx.line_to(x + 32, y + 16)
        ctx.stroke()

    def backroom_lines(ctx, x, y):
        ctx.set_source_rgba(*hex_rgba("#7C7A72", 0.35))
        ctx.set_line_width(1.4)
        ctx.move_to(x - 36, y + 6)
        ctx.line_to(x + 36, y - 6)
        ctx.stroke()

    def dock_hazard(ctx, x, y):
        ctx.set_source_rgb(*hex_rgb(MUSTARD))
        for k in (-2, 0, 2):
            ctx.move_to(x - 16 + k * 12, y + 18 - k * 6)
            ctx.line_to(x - 6 + k * 12, y + 23 - k * 6)
            ctx.set_line_width(5.5)
            ctx.stroke()

    base_tile("grass_unowned", "#89B46E", "#6F9756", lip=0, decor_fn=grass_unowned)
    base_tile("grass_owned", "#9BC973", "#6F9F4D", lip=0, decor_fn=grass_owned)
    base_tile("sidewalk", "#DFD6C5", "#BFB4A2", lip=4, decor_fn=sidewalk_joints)
    base_tile("road", "#555A60", "#42464B", lip=0)
    base_tile("road_dashed", "#555A60", "#42464B", lip=0, decor_fn=road_stripe)
    base_tile("crosswalk", "#555A60", "#42464B", lip=0, decor_fn=crosswalk_stripes)
    base_tile("parking", "#5B6066", "#42464B", lip=0, decor_fn=parking_lines)
    base_tile("loading_tarmac", "#696D70", "#4D5054", lip=0, decor_fn=dock_hazard)
    base_tile("backroom", "#BEB8AE", "#918B81", lip=2, decor_fn=backroom_lines)

    # 6 upgradeable interior floor styles
    base_tile("floor_pine", "#D8B88C", "#A88456", lip=2, decor_fn=pine_planks)
    base_tile("floor_checker", "#F6F0E3", "#C7BDA8", lip=2, decor_fn=checker_vinyl)
    base_tile("floor_terrazzo", "#F2E9D8", "#C8BCA8", lip=2, decor_fn=terrazzo)
    base_tile("floor_oak", "#BE8E5B", "#8D6337", lip=2, decor_fn=oak_parquet)
    base_tile("floor_slate", "#59636E", "#3E464F", lip=2, decor_fn=slate_tile)
    base_tile("floor_marble", "#FAF6EE", "#D7CBB3", lip=2, decor_fn=marble_tile)


# ---------------------------------------------------------------------------
# 2. WALLS, DOORS, TREES & VEHICLES
# ---------------------------------------------------------------------------
def gen_walls_and_props():
    out = os.path.join(OUT_WORLD, "walls")
    os.makedirs(out, exist_ok=True)
    # 128x160 canvas, tile center (64, 124)

    def wall_segment(name, side, h, top_c, face_c, stripe_c=None, window=False, door=None, dock=False):
        surf, ctx = new_ctx(128, 160)
        cx, cy = 64, 124
        # Wall sits along back-left (NE edge: top->right? Actually in iso diamond:
        # top=(64,92), left=(0,124), right=(128,124), bottom=(64,156)
        # NW edge connects left(0,124) -> top(64,92)
        # NE edge connects top(64,92) -> right(128,124)
        # SW edge connects left(0,124) -> bottom(64,156)
        # SE edge connects bottom(64,156) -> right(128,124)
        if side == "nw":
            x0, y0, x1, y1 = cx - 64, cy, cx, cy - 32
            thx, thy = 6, 3  # thickness inward toward SE
        elif side == "ne":
            x0, y0, x1, y1 = cx, cy - 32, cx + 64, cy
            thx, thy = -6, 3
        elif side == "sw":
            x0, y0, x1, y1 = cx - 64, cy, cx, cy + 32
            thx, thy = 6, -3
        else:  # se
            x0, y0, x1, y1 = cx, cy + 32, cx + 64, cy
            thx, thy = -6, -3

        # Main wall face
        ctx.new_path()
        ctx.move_to(x0, y0)
        ctx.line_to(x1, y1)
        ctx.line_to(x1, y1 - h)
        ctx.line_to(x0, y0 - h)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(face_c))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.4)
        ctx.stroke()

        # Wainscot base band
        wh = min(20, h * 0.32)
        ctx.new_path()
        ctx.move_to(x0, y0)
        ctx.line_to(x1, y1)
        ctx.line_to(x1, y1 - wh)
        ctx.line_to(x0, y0 - wh)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(stripe_c if stripe_c else SAND))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(1.8)
        ctx.stroke()

        # Top cap thickness
        ctx.new_path()
        ctx.move_to(x0, y0 - h)
        ctx.line_to(x1, y1 - h)
        ctx.line_to(x1 + thx, y1 - h + thy)
        ctx.line_to(x0 + thx, y0 - h + thy)
        ctx.close_path()
        ctx.set_source_rgb(*hex_rgb(top_c))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()

        if window and h > 40:
            # Bright shop window
            def lerp(t):
                return x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            ax, ay = lerp(0.18)
            bx, by = lerp(0.82)
            ctx.new_path()
            ctx.move_to(ax, ay - 24)
            ctx.line_to(bx, by - 24)
            ctx.line_to(bx, by - h + 16)
            ctx.line_to(ax, ay - h + 16)
            ctx.close_path()
            ctx.set_source_rgb(*hex_rgb(GLASS))
            ctx.fill_preserve()
            ctx.set_source_rgb(*hex_rgb(INK))
            ctx.set_line_width(2.2)
            ctx.stroke()
            # Diagonal glare
            ctx.new_path()
            mx0, my0 = lerp(0.28)
            mx1, my1 = lerp(0.45)
            ctx.move_to(mx0, my0 - 28)
            ctx.line_to(mx1, my1 - 28)
            ctx.line_to(mx1 + 10, my1 - h + 20)
            ctx.line_to(mx0 + 10, my0 - h + 20)
            ctx.close_path()
            ctx.set_source_rgba(*hex_rgba(GLASS_HI, 0.7))
            ctx.fill()

        if door and h > 40:
            def lerp(t):
                return x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            t0, t1 = (0.12, 0.88) if door == "double" else (0.24, 0.76)
            ax, ay = lerp(t0)
            bx, by = lerp(t1)
            dh = 58
            ctx.new_path()
            ctx.move_to(ax, ay)
            ctx.line_to(bx, by)
            ctx.line_to(bx, by - dh)
            ctx.line_to(ax, ay - dh)
            ctx.close_path()
            ctx.set_source_rgb(*hex_rgb("#8CCDE8" if door == "double" else WOOD_L))
            ctx.fill_preserve()
            ctx.set_source_rgb(*hex_rgb(INK))
            ctx.set_line_width(2.4)
            ctx.stroke()
            # Awning mini lip above door
            mx, my = (ax + bx) * 0.5, (ay + by) * 0.5
            ctx.new_path()
            ctx.move_to(ax - 2, ay - dh)
            ctx.line_to(bx + 2, by - dh)
            ctx.line_to(bx + 2, by - dh - 14)
            ctx.line_to(ax - 2, ay - dh - 14)
            ctx.close_path()
            ctx.set_source_rgb(*hex_rgb(TERRA))
            ctx.fill_preserve()
            ctx.set_source_rgb(*hex_rgb(INK))
            ctx.stroke()
            if door == "double":
                ctx.move_to(mx, my)
                ctx.line_to(mx, my - dh)
                ctx.set_line_width(2.2)
                ctx.stroke()

        if dock and h > 40:
            def lerp(t):
                return x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            ax, ay = lerp(0.14)
            bx, by = lerp(0.86)
            dh = 62
            ctx.new_path()
            ctx.move_to(ax, ay)
            ctx.line_to(bx, by)
            ctx.line_to(bx, by - dh)
            ctx.line_to(ax, ay - dh)
            ctx.close_path()
            ctx.set_source_rgb(*hex_rgb("#87929B"))
            ctx.fill_preserve()
            ctx.set_source_rgb(*hex_rgb(INK))
            ctx.set_line_width(2.4)
            ctx.stroke()
            # Roll-up horizontal slats
            ctx.set_source_rgb(*hex_rgb("#5E676E"))
            ctx.set_line_width(1.6)
            for s_h in range(10, dh, 10):
                ctx.move_to(ax, ay - s_h)
                ctx.line_to(bx, by - s_h)
                ctx.stroke()
            # Yellow safety bumper
            ctx.set_source_rgb(*hex_rgb(MUSTARD))
            ctx.set_line_width(5.0)
            ctx.move_to(ax, ay - 2)
            ctx.line_to(bx, by - 2)
            ctx.stroke()

        save_surf(surf, os.path.join(out, f"{name}.png"))

    for side in ("nw", "ne"):
        wall_segment(f"wall_tall_{side}", side, 76, CREAM, "#F2E9D8", "#C9A57C")
        wall_segment(f"wall_window_{side}", side, 76, CREAM, "#F2E9D8", "#C9A57C", window=True)
        wall_segment(f"wall_door_{side}", side, 76, CREAM, "#F2E9D8", TERRA, door="single")
        wall_segment(f"wall_double_door_{side}", side, 76, CREAM, "#F2E9D8", LEAF, door="double")
        wall_segment(f"wall_dock_{side}", side, 76, "#B5BDC2", "#DFE3E6", MUSTARD, dock=True)
        wall_segment(f"wall_backroom_{side}", side, 72, "#DCD6CA", "#CECBC2", "#8E8A82")
    for side in ("sw", "se"):
        wall_segment(f"wall_cut_{side}", side, 16, "#E3D6BE", "#C9BA9E", "#A08C70")
        wall_segment(f"wall_door_{side}", side, 16, TERRA, "#E2B5A7", TERRA)
        wall_segment(f"wall_double_door_{side}", side, 16, LEAF, "#C2DFC8", LEAF)
        wall_segment(f"wall_backroom_{side}", side, 16, "#DCD6CA", "#BEBBB3", "#8E8A82")
        wall_segment(f"wall_dock_{side}", side, 16, MUSTARD, "#CED4D8", MUSTARD)

    # Sidewalk tree prop
    surf, ctx = new_ctx(128, 160)
    cx, cy = 64, 128
    # Shadow
    ctx.set_source_rgba(*hex_rgba(INK, 0.2))
    ctx.save()
    ctx.translate(cx + 8, cy + 2)
    ctx.scale(1.0, 0.45)
    ctx.arc(0, 0, 34, 0, 2 * math.pi)
    ctx.restore()
    ctx.fill()
    # Trunk
    rounded_rect(ctx, cx - 8, cy - 42, 16, 44, 5)
    ctx.set_source_rgb(*hex_rgb(WOOD_R))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.set_line_width(2.6)
    ctx.stroke()
    # Canopy blobs
    for ox, oy, r, col in [(-18, -56, 22, LEAF), (18, -54, 21, LEAF), (0, -76, 26, LEAF_L), (-10, -68, 18, "#72C482")]:
        ctx.set_source_rgb(*hex_rgb(col))
        ctx.arc(cx + ox, cy + oy, r, 0, 2 * math.pi)
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.6)
        ctx.stroke()
    save_surf(surf, os.path.join(OUT_WORLD, "tree.png"))

    # Parked Customer Car (3 cozy colors) + Delivery Box Van
    veh_out = os.path.join(OUT_WORLD, "vehicles")
    os.makedirs(veh_out, exist_ok=True)
    for cname, body_c in [("car_red", TERRA), ("car_blue", COBALT), ("car_cream", "#E5CA78")]:
        s, c = new_ctx(192, 144)
        # Soft drop shadow
        c.set_source_rgba(*hex_rgba(INK, 0.24))
        c.save()
        c.translate(98, 108)
        c.scale(1.0, 0.48)
        c.arc(0, 0, 56, 0, 2 * math.pi)
        c.restore()
        c.fill()
        iso_box(c, 96, 114, 48, 24, 26, 13, 24, lighten(body_c, 0.12), body_c, darken(body_c, 0.18), ink_w=2.8)
        iso_box(c, 84, 86, 28, 14, 20, 10, 18, GLASS_HI, GLASS, "#9CCBE0", ink_w=2.5)
        # Wheels
        for wx, wy in [(64, 96), (92, 112), (116, 99)]:
            c.set_source_rgb(*hex_rgb(INK))
            c.arc(wx, wy, 7.5, 0, 2 * math.pi)
            c.fill()
            c.set_source_rgb(*hex_rgb(STEEL_T))
            c.arc(wx, wy, 3.2, 0, 2 * math.pi)
            c.fill()
        save_surf(s, os.path.join(veh_out, f"{cname}.png"))

    # Delivery Box Van
    s, c = new_ctx(192, 144)
    c.set_source_rgba(*hex_rgba(INK, 0.26))
    c.save()
    c.translate(98, 112)
    c.scale(1.0, 0.46)
    c.arc(0, 0, 68, 0, 2 * math.pi)
    c.restore()
    c.fill()
    # Cargo box
    iso_box(c, 104, 114, 52, 26, 30, 15, 52, CREAM, LINEN, "#D4C6AE", ink_w=3.0)
    # Green Shelf Life stripe along box
    c.new_path()
    c.move_to(104, 94)
    c.line_to(52, 68)
    c.line_to(52, 78)
    c.line_to(104, 104)
    c.close_path()
    c.set_source_rgb(*hex_rgb(LEAF))
    c.fill()
    # Cab
    iso_box(c, 52, 92, 22, 11, 24, 12, 34, "#FFE7B2", TERRA, TERRA_D, ink_w=2.8)
    iso_box(c, 48, 70, 14, 7, 16, 8, 12, GLASS_HI, GLASS, "#88BFD6", ink_w=2.0)
    for wx, wy in [(42, 96), (62, 106), (112, 116), (130, 104)]:
        c.set_source_rgb(*hex_rgb(INK))
        c.arc(wx, wy, 8.5, 0, 2 * math.pi)
        c.fill()
        c.set_source_rgb(*hex_rgb(CREAM))
        c.arc(wx, wy, 3.5, 0, 2 * math.pi)
        c.fill()
    save_surf(s, os.path.join(veh_out, "delivery_van.png"))


# ---------------------------------------------------------------------------
# 3. FIXTURES (4 fill states: empty, low, medium, full)
# ---------------------------------------------------------------------------
def draw_shelf_items(ctx, cx, cy, h, item_colors, fill_level):
    """Draw recessed dark interior shelf bays on the front-left face and neatly seat products inside."""
    counts = {"empty": 0, "low": 2, "medium": 4, "full": 6}[fill_level]
    # Recessed bays parallel to front-left face: (cx, cy) -> (cx-40, cy-20)
    tiers = [(0.26, 0.48), (0.56, 0.78)] if h >= 44 else [(0.42, 0.76)]
    for ti, (f0, f1) in enumerate(tiers):
        t0, t1 = 0.14, 0.86
        ax, ay = cx - 40 * t0, cy - 20 * t0 - h * f0
        bx, by = cx - 40 * t1, cy - 20 * t1 - h * f0
        ctx.new_path()
        ctx.move_to(ax, ay)
        ctx.line_to(bx, by)
        ctx.line_to(bx, cy - 20 * t1 - h * f1)
        ctx.line_to(ax, cy - 20 * t0 - h * f1)
        ctx.close_path()
        ctx.set_source_rgba(*hex_rgba("#2B211C", 0.34))
        ctx.fill_preserve()
        ctx.set_source_rgba(*hex_rgba(INK, 0.65))
        ctx.set_line_width(1.6)
        ctx.stroke()

        # Draw neat seated product cartons inside the bay (3 per tier)
        for slot in range(3):
            item_idx = ti * 3 + slot
            if item_idx >= counts:
                continue
            st = t0 + 0.08 + slot * 0.22
            st2 = st + 0.16
            x0 = cx - 40 * st
            y0 = cy - 20 * st - h * (f0 + 0.03)
            x1 = cx - 40 * st2
            y1 = cy - 20 * st2 - h * (f0 + 0.03)
            ih = h * (f1 - f0 - 0.08)
            col = item_colors[(item_idx + ti) % len(item_colors)]
            ctx.new_path()
            ctx.move_to(x0, y0)
            ctx.line_to(x1, y1)
            ctx.line_to(x1, y1 - ih)
            ctx.line_to(x0, y0 - ih)
            ctx.close_path()
            ctx.set_source_rgb(*hex_rgb(col))
            ctx.fill_preserve()
            ctx.set_source_rgb(*hex_rgb(INK))
            ctx.set_line_width(1.3)
            ctx.stroke()
            # Bright product label stripe
            ctx.new_path()
            ctx.move_to(x0, y0 - ih * 0.48)
            ctx.line_to(x1, y1 - ih * 0.48)
            ctx.line_to(x1, y1 - ih * 0.68)
            ctx.line_to(x0, y0 - ih * 0.68)
            ctx.close_path()
            ctx.set_source_rgba(1, 1, 1, 0.45)
            ctx.fill()


def gen_fixtures():
    out = os.path.join(OUT_WORLD, "fixtures")
    os.makedirs(out, exist_ok=True)
    fills = ("empty", "low", "medium", "full")

    defs = [
        # (id, base_style, h, top_c, left_c, right_c, item_colors)
        ("snack_gondola", "gondola", 52, WOOD_T, WOOD_L, WOOD_R, [TERRA, MUSTARD, "#4F9CD4", "#E6804A"]),
        ("bev_cooler", "cooler", 62, STEEL_T, "#D8EDF7", STEEL_R, ["#D95338", "#3B8C52", "#2E6F9E", "#E8A825"]),
        ("grocery_shelf", "gondola", 58, WOOD_T, "#B98856", "#8B6037", ["#E8A825", "#D95338", "#FAF4E8", "#3B8C52"]),
        ("produce_bin", "bin", 32, WOOD_T, WOOD_L, WOOD_R, ["#D95338", "#6CB555", "#F0A830", "#E8C943"]),
        ("greens_island", "bin", 34, "#7FBF7B", WOOD_L, WOOD_R, ["#43944E", "#6CC269", "#9DD46B", "#31733E"]),
        ("chest_freezer", "freezer", 34, "#E9F4F9", "#CBDCE6", "#A7BAC7", ["#B6E0F2", "#7BC2E3", "#FAF4E8", "#63A0C7"]),
        ("upright_freezer", "cooler", 66, "#D9ECF5", "#E8F5FB", "#9DB2C0", ["#7BC2E3", "#D95338", "#FAF4E8", "#E8A825"]),
        ("dairy_case", "cooler", 58, "#EFF6FA", "#E0F0F8", "#9DB3C0", ["#FAF4E8", "#2E6F9E", "#F5D06B", "#CFE6F2"]),
        ("bakery_oven", "oven", 64, "#BA754D", "#C9855A", "#8C5432", ["#DF9F45", "#F2CE85", "#9B5C2E"]),
        ("pastry_case", "counter", 42, "#EAF6FC", WOOD_L, WOOD_R, ["#E6A852", "#F2D59B", "#C96A5B", "#FAF4E8"]),
        ("deli_counter", "counter", 42, "#EAF6FC", "#D9C3A3", "#AB9371", ["#D97A64", "#E6B86A", "#689E5C", "#F2E2C4"]),
        ("meat_counter", "counter", 40, "#EAF6FC", "#E8DCDC", "#B5A5A5", ["#D96666", "#F2A2A2", "#9CD3E6", "#FAF4E8"]),
        ("household_rack", "rack", 60, STEEL_T, STEEL_L, STEEL_R, ["#2E6F9E", "#E8A825", "#FAF4E8", "#5BB3A6"]),
        ("electronics_display", "display", 46, "#3D444C", "#545D66", "#2E343A", ["#64B5F6", "#2A2E33", "#E8A825", "#D95338"]),
        ("clothing_rack", "clothing", 56, WOOD_T, STEEL_L, STEEL_R, [TERRA, COBALT, MUSTARD, PLUM]),
        ("pharmacy_counter", "counter", 44, "#F5FAF8", "#CDE8DC", "#9EC4B2", ["#3B8C52", "#2E6F9E", "#FAF4E8", "#D95338"]),
        ("furniture_showroom", "showroom", 36, "#DFC8A6", "#BFA47E", "#997F5C", ["#6C8EAD", "#C96F53", "#6B9970"]),
        ("garden_rack", "bin", 36, "#B96C4B", "#A35C3E", "#80462E", ["#43944E", "#E8A825", "#D95338", "#C873B8"]),
        ("food_court_counter", "oven", 48, "#E8A825", TERRA, TERRA_D, ["#F2D18B", "#D95338", "#6E4A36", "#FAF4E8"]),
        ("cafe_table", "table", 30, "#F6E9D0", "#D1533A", "#A83B26", []),
        ("storage_rack", "rack", 66, "#9CA6AD", "#7F8990", "#616A70", ["#C99C67", "#B88A55", "#A67948"]),
        ("cold_storage", "freezer", 68, "#C7DBE8", "#DFEEF7", "#9AB0C0", ["#7BC2E3", "#FAF4E8"]),
        ("checkout_vintage", "checkout", 38, WOOD_T, WOOD_L, WOOD_R, [MUSTARD]),
        ("checkout_lane", "checkout", 38, "#3B8C52", "#343B40", "#22272B", [TERRA, MUSTARD]),
        ("checkout_express", "checkout", 38, "#D95338", "#ECE3D3", "#C7BDA9", [LEAF]),
        ("checkout_self", "self_checkout", 46, "#D8E5EE", "#46515A", "#2F373E", [COBALT, LEAF]),
    ]

    for fid, style, h, top_c, left_c, right_c, colors in defs:
        for fill in fills:
            surf, ctx = new_ctx(128, 160)
            cx, cy = 64, 146
            # Contact shadow
            ctx.set_source_rgba(*hex_rgba(INK, 0.20))
            diamond(ctx, cx, cy - 16, 48, 24)
            ctx.fill()

            if style == "table":
                # Bistro pole + round umbrella!
                iso_box(ctx, cx, cy - 16, 12, 6, 12, 6, 4, STEEL_R, STEEL_L, STEEL_R, ink_w=2.0)
                ctx.set_source_rgb(*hex_rgb(STEEL_R))
                ctx.set_line_width(4.5)
                ctx.move_to(cx, cy - 22)
                ctx.line_to(cx, cy - 58)
                ctx.stroke()
                # Table top
                ctx.save()
                ctx.translate(cx, cy - 42)
                ctx.scale(1.0, 0.5)
                ctx.arc(0, 0, 26, 0, 2 * math.pi)
                ctx.restore()
                ctx.set_source_rgb(*hex_rgb(CREAM))
                ctx.fill_preserve()
                ctx.set_source_rgb(*hex_rgb(INK))
                ctx.set_line_width(2.4)
                ctx.stroke()
                # Umbrella canopy
                ctx.new_path()
                ctx.move_to(cx - 42, cy - 72)
                ctx.curve_to(cx - 22, cy - 104, cx + 22, cy - 104, cx + 42, cy - 72)
                ctx.curve_to(cx + 16, cy - 60, cx - 16, cy - 60, cx - 42, cy - 72)
                ctx.close_path()
                ctx.set_source_rgb(*hex_rgb(TERRA))
                ctx.fill_preserve()
                ctx.set_source_rgb(*hex_rgb(INK))
                ctx.set_line_width(2.6)
                ctx.stroke()
            elif style == "self_checkout":
                for ox, oy in [(-18, -6), (18, 6)]:
                    iso_box(ctx, cx + ox, cy + oy - 12, 14, 7, 14, 7, 36, top_c, left_c, right_c, ink_w=2.2)
                    iso_box(ctx, cx + ox, cy + oy - 48, 12, 6, 6, 3, 18, "#46515A", "#68C4E8", "#353E45", ink_w=2.0)
            elif style == "checkout":
                iso_box(ctx, cx, cy - 8, 42, 21, 22, 11, h, top_c, left_c, right_c, ink_w=2.6)
                # Little register box + screen on top
                iso_box(ctx, cx - 6, cy - 8 - h, 12, 6, 12, 6, 16, "#5C666E", "#41484E", "#2F353A", ink_w=2.0)
                # Accent glowing green light
                ctx.set_source_rgb(*hex_rgb(colors[0] if colors else MUSTARD))
                ctx.arc(cx - 12, cy - 22 - h, 4.0, 0, 2 * math.pi)
                ctx.fill()
            elif style == "showroom":
                iso_box(ctx, cx, cy - 10, 44, 22, 42, 21, 10, top_c, left_c, right_c, ink_w=2.4)
                if fill != "empty":
                    # Sofa on platform
                    iso_box(ctx, cx + 2, cy - 22, 32, 16, 16, 8, 16, lighten(colors[0], 0.14), colors[0], darken(colors[0], 0.2), ink_w=2.2)
                    iso_box(ctx, cx + 10, cy - 34, 32, 16, 6, 3, 14, lighten(colors[0], 0.18), colors[0], darken(colors[0], 0.2), ink_w=2.0)
            elif style == "clothing":
                iso_box(ctx, cx, cy - 14, 36, 18, 22, 11, 10, WOOD_T, WOOD_L, WOOD_R, ink_w=2.2)
                # Steel garment rails
                ctx.set_source_rgb(*hex_rgb(INK))
                ctx.set_line_width(4.5)
                ctx.move_to(cx - 26, cy - 24)
                ctx.line_to(cx - 26, cy - 68)
                ctx.move_to(cx + 12, cy - 42)
                ctx.line_to(cx + 12, cy - 86)
                ctx.move_to(cx - 28, cy - 66)
                ctx.line_to(cx + 14, cy - 84)
                ctx.stroke()
                # Hanging shirts based on fill
                n = {"empty": 0, "low": 2, "medium": 3, "full": 5}[fill]
                for i in range(n):
                    t = (i + 0.5) / 5.0
                    sx = cx - 24 + 34 * t
                    sy = cy - 64 - 16 * t
                    col = colors[i % len(colors)]
                    rounded_rect(ctx, sx - 6, sy, 12, 24, 3)
                    ctx.set_source_rgb(*hex_rgb(col))
                    ctx.fill_preserve()
                    ctx.set_source_rgb(*hex_rgb(INK))
                    ctx.set_line_width(1.6)
                    ctx.stroke()
            elif style == "bin":
                iso_box(ctx, cx, cy - 10, 42, 21, 28, 14, h, top_c, left_c, right_c, ink_w=2.5)
                # Slanted colorful produce/plant mounds right on top surface
                n = {"empty": 0, "low": 2, "medium": 4, "full": 6}[fill]
                offsets = [(-18, -14), (-2, -22), (14, -30), (-6, -8), (10, -16), (-2, -32)]
                for k in range(n):
                    ox, oy = offsets[k]
                    ctx.set_source_rgb(*hex_rgb(colors[k % len(colors)]))
                    ctx.arc(cx + ox, cy - 18 - h + oy * 0.55, 7.2, 0, 2 * math.pi)
                    ctx.fill_preserve()
                    ctx.set_source_rgb(*hex_rgb(INK))
                    ctx.set_line_width(1.6)
                    ctx.stroke()
            elif style == "freezer":
                iso_box(ctx, cx, cy - 10, 42, 21, 26, 13, h, top_c, left_c, right_c, ink_w=2.6)
                # Frosted glass top panel
                diamond(ctx, cx - 8, cy - 10 - h - 18, 28, 14)
                ctx.set_source_rgba(*hex_rgba(GLASS, 0.8))
                ctx.fill_preserve()
                ctx.set_source_rgb(*hex_rgb(INK))
                ctx.set_line_width(2.0)
                ctx.stroke()
                if fill != "empty":
                    draw_shelf_items(ctx, cx, cy - 10, h, colors, fill)
            elif style == "cooler":
                iso_box(ctx, cx, cy - 10, 42, 21, 24, 12, h, top_c, left_c, right_c, ink_w=2.6)
                draw_shelf_items(ctx, cx, cy - 10, h, colors, fill)
                # Glossy glass doors overlay on front-left face
                ctx.new_path()
                ctx.move_to(cx - 5, cy - 18)
                ctx.line_to(cx - 37, cy - 34)
                ctx.line_to(cx - 37, cy - 34 - h + 18)
                ctx.line_to(cx - 5, cy - 18 - h + 18)
                ctx.close_path()
                ctx.set_source_rgba(*hex_rgba(GLASS, 0.28))
                ctx.fill_preserve()
                ctx.set_source_rgb(*hex_rgb(INK))
                ctx.set_line_width(2.0)
                ctx.stroke()
                # Subtle door divider & diagonal glint
                ctx.move_to(cx - 21, cy - 26)
                ctx.line_to(cx - 21, cy - 26 - h + 18)
                ctx.set_line_width(1.6)
                ctx.stroke()
            else:
                iso_box(ctx, cx, cy - 10, 40, 20, 24, 12, h, top_c, left_c, right_c, ink_w=2.5)
                if style == "oven" and fill != "empty":
                    # Warm glowing oven window
                    ctx.new_path()
                    ctx.move_to(cx - 8, cy - 32)
                    ctx.line_to(cx - 34, cy - 45)
                    ctx.line_to(cx - 34, cy - 66)
                    ctx.line_to(cx - 8, cy - 53)
                    ctx.close_path()
                    ctx.set_source_rgb(*hex_rgb("#FFBF59"))
                    ctx.fill_preserve()
                    ctx.set_source_rgb(*hex_rgb(INK))
                    ctx.set_line_width(2.0)
                    ctx.stroke()
                else:
                    draw_shelf_items(ctx, cx, cy - 10, h, colors, fill)

            save_surf(surf, os.path.join(out, f"{fid}_{fill}.png"))


# ---------------------------------------------------------------------------
# 4. CUSTOMERS & EMPLOYEES (64x96, feet at 32, 84)
# ---------------------------------------------------------------------------
def draw_character(path, shirt_c, pants_c, skin_c, hair_c, hat_c=None, prop=None, bob=0):
    surf, ctx = new_ctx(64, 96)
    cx, fy = 32, 84
    # Ground shadow
    ctx.set_source_rgba(*hex_rgba(INK, 0.22))
    ctx.save()
    ctx.translate(cx, fy + 2)
    ctx.scale(1.0, 0.42)
    ctx.arc(0, 0, 16, 0, 2 * math.pi)
    ctx.restore()
    ctx.fill()

    y = fy - bob
    # Legs
    for ox in (-5, 5):
        rounded_rect(ctx, cx + ox - 3.5, y - 20, 7, 19, 3)
        ctx.set_source_rgb(*hex_rgb(pants_c))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()
    # Torso / uniform
    rounded_rect(ctx, cx - 12, y - 46, 24, 29, 7)
    ctx.set_source_rgb(*hex_rgb(shirt_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.set_line_width(2.4)
    ctx.stroke()
    # Head
    ctx.set_source_rgb(*hex_rgb(skin_c))
    ctx.arc(cx, y - 58, 12.5, 0, 2 * math.pi)
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.set_line_width(2.4)
    ctx.stroke()
    # Hair cap
    ctx.new_path()
    ctx.arc(cx, y - 60, 12.8, math.pi * 0.92, math.pi * 2.08)
    ctx.close_path()
    ctx.set_source_rgb(*hex_rgb(hair_c))
    ctx.fill_preserve()
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.set_line_width(2.0)
    ctx.stroke()
    # Friendly eyes
    ctx.set_source_rgb(*hex_rgb(INK))
    ctx.arc(cx - 4, y - 56, 1.8, 0, 2 * math.pi)
    ctx.arc(cx + 4, y - 56, 1.8, 0, 2 * math.pi)
    ctx.fill()

    if hat_c:
        rounded_rect(ctx, cx - 13, y - 74, 26, 9, 4)
        ctx.set_source_rgb(*hex_rgb(hat_c))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()

    if prop == "basket":
        rounded_rect(ctx, cx + 8, y - 30, 16, 13, 3)
        ctx.set_source_rgb(*hex_rgb(TERRA))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()
    elif prop == "cart":
        ctx.new_path()
        ctx.move_to(cx + 8, y - 32)
        ctx.line_to(cx + 28, y - 32)
        ctx.line_to(cx + 24, y - 14)
        ctx.line_to(cx + 8, y - 14)
        ctx.close_path()
        ctx.set_source_rgba(*hex_rgba(STEEL_T, 0.85))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()
        ctx.set_source_rgb(*hex_rgb(MUSTARD))
        ctx.arc(cx + 18, y - 28, 4.5, 0, 2 * math.pi)
        ctx.fill()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.arc(cx + 11, y - 10, 3.0, 0, 2 * math.pi)
        ctx.arc(cx + 23, y - 10, 3.0, 0, 2 * math.pi)
        ctx.fill()
    elif prop == "box":
        rounded_rect(ctx, cx - 10, y - 38, 22, 16, 2)
        ctx.set_source_rgb(*hex_rgb("#C99C67"))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(2.0)
        ctx.stroke()
    elif prop == "broom":
        ctx.set_source_rgb(*hex_rgb(WOOD_L))
        ctx.set_line_width(3.0)
        ctx.move_to(cx + 13, y - 56)
        ctx.line_to(cx + 18, y - 10)
        ctx.stroke()
        rounded_rect(ctx, cx + 11, y - 13, 14, 7, 2)
        ctx.set_source_rgb(*hex_rgb(MUSTARD))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(1.8)
        ctx.stroke()
    elif prop == "clipboard":
        rounded_rect(ctx, cx + 8, y - 36, 12, 16, 2)
        ctx.set_source_rgb(*hex_rgb(CREAM))
        ctx.fill_preserve()
        ctx.set_source_rgb(*hex_rgb(INK))
        ctx.set_line_width(1.8)
        ctx.stroke()
    elif prop == "badge":
        ctx.set_source_rgb(*hex_rgb(MUSTARD))
        ctx.arc(cx - 5, y - 35, 3.2, 0, 2 * math.pi)
        ctx.fill()

    save_surf(surf, path)


def gen_characters():
    cout = os.path.join(OUT_WORLD, "customers")
    eout = os.path.join(OUT_WORLD, "employees")
    os.makedirs(cout, exist_ok=True)
    os.makedirs(eout, exist_ok=True)

    palettes = [
        ("#E06D53", "#3B4A59", "#F1C9A5", "#3A281E"),
        ("#4D94B8", "#4A433E", "#C68E64", "#231C18"),
        ("#66A868", "#3B4252", "#F5D7BC", "#8E522B"),
        ("#E0A838", "#3E4B5E", "#9C6744", "#1F1A18"),
        ("#9B6BA8", "#3D3A45", "#F0C39E", "#5A3825"),
        ("#D47A92", "#475569", "#D9A47C", "#2E221D"),
    ]
    for i, (sh, pa, sk, ha) in enumerate(palettes):
        draw_character(os.path.join(cout, f"cust_{i}.png"), sh, pa, sk, ha, prop=None)
        draw_character(os.path.join(cout, f"cust_{i}_basket.png"), sh, pa, sk, ha, prop="basket")
        draw_character(os.path.join(cout, f"cust_{i}_cart.png"), sh, pa, sk, ha, prop="cart")

    roles = [
        ("cashier", TERRA, "#38414A", "#F0C8A4", "#4A3222", TERRA, None),
        ("stocker", LEAF, "#475361", "#D49B6F", "#2B211A", LEAF, "box"),
        ("cleaner", COBALT, "#2D4C66", "#EBC19B", "#6B4226", COBALT, "broom"),
        ("inventory_manager", "#C49552", "#3A3A3A", "#B57B52", "#211915", None, "clipboard"),
        ("security", "#2F4159", "#222E3D", "#E6BC94", "#33261E", "#222E3D", "badge"),
        ("department_manager", PLUM, "#33333A", "#F2CEAD", "#5E3B25", None, "clipboard"),
        ("delivery_personnel", "#E5B425", "#3C4650", "#A66E46", "#231B16", "#D95338", "box"),
        ("store_manager", "#3E2F28", "#2B221E", "#F0C8A4", "#3B281E", None, "badge"),
    ]
    for rid, sh, pa, sk, ha, hat, prop in roles:
        draw_character(os.path.join(eout, f"{rid}.png"), sh, pa, sk, ha, hat_c=hat, prop=prop)


# ---------------------------------------------------------------------------
# 5. PROPS (crates, spill, dust, coin) & UI ICONS + 34 ACHIEVEMENT BADGES
# ---------------------------------------------------------------------------
def gen_props_and_icons():
    pout = os.path.join(OUT_WORLD, "props")
    os.makedirs(pout, exist_ok=True)
    os.makedirs(OUT_ICONS, exist_ok=True)
    os.makedirs(OUT_ACH, exist_ok=True)

    # Floor spill
    s, c = new_ctx(64, 48)
    c.set_source_rgba(*hex_rgba("#76C1D9", 0.78))
    c.save()
    c.translate(32, 24)
    c.scale(1.2, 0.55)
    c.arc(0, 0, 18, 0, 2 * math.pi)
    c.restore()
    c.fill_preserve()
    c.set_source_rgba(*hex_rgba("#3D8096", 0.65))
    c.set_line_width(2.0)
    c.stroke()
    save_surf(s, os.path.join(pout, "spill.png"))

    # Stock crate
    s, c = new_ctx(64, 64)
    iso_box(c, 32, 54, 18, 9, 18, 9, 20, "#D9AE73", "#BE8E54", "#996F3C", ink_w=2.4)
    save_surf(s, os.path.join(pout, "crate.png"))

    # UI Icons (192x192 crisp vector-rendered badge icons for high-DPI Android displays)
    def icon_badge(name, bg, draw_fn):
        s, c = new_ctx(192, 192)
        c.scale(2.0, 2.0)
        rounded_rect(c, 8, 8, 80, 80, 22)
        c.set_source_rgb(*hex_rgb(bg))
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(5.0)
        c.stroke()
        draw_fn(c)
        save_surf(s, os.path.join(OUT_ICONS, f"{name}.png"))

    def draw_build(c):
        c.set_source_rgb(*hex_rgb(CREAM))
        c.rectangle(30, 44, 36, 26)
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(4)
        c.stroke()
        c.new_path()
        c.move_to(22, 46)
        c.line_to(48, 22)
        c.line_to(74, 46)
        c.close_path()
        c.set_source_rgb(*hex_rgb(MUSTARD))
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.stroke()

    def draw_stock(c):
        iso_box(c, 48, 72, 22, 11, 22, 11, 26, "#F4C97A", CREAM, SAND, ink_w=4.0)

    def draw_staff(c):
        c.set_source_rgb(*hex_rgb(CREAM))
        c.arc(48, 36, 13, 0, 2 * math.pi)
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(4)
        c.stroke()
        rounded_rect(c, 26, 52, 44, 22, 10)
        c.set_source_rgb(*hex_rgb(CREAM))
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.stroke()

    def draw_depts(c):
        for x, y, col in [(24, 26, TERRA), (52, 26, LEAF), (24, 52, COBALT), (52, 52, MUSTARD)]:
            rounded_rect(c, x, y, 20, 20, 5)
            c.set_source_rgb(*hex_rgb(col))
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.set_line_width(3.5)
            c.stroke()

    def draw_goals(c):
        c.new_path()
        for i in range(10):
            ang = -math.pi / 2 + i * math.pi / 5
            rad = 26 if i % 2 == 0 else 12
            px = 48 + math.cos(ang) * rad
            py = 49 + math.sin(ang) * rad
            if i == 0:
                c.move_to(px, py)
            else:
                c.line_to(px, py)
        c.close_path()
        c.set_source_rgb(*hex_rgb(MUSTARD))
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(4.0)
        c.stroke()

    def draw_gear(c):
        c.set_source_rgb(*hex_rgb(CREAM))
        c.arc(48, 48, 20, 0, 2 * math.pi)
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(5)
        c.stroke()
        c.set_source_rgb(*hex_rgb(UMBER))
        c.arc(48, 48, 8, 0, 2 * math.pi)
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(3.5)
        c.stroke()

    def draw_finance(c):
        for x, h, col in [(24, 24, TERRA), (42, 36, MUSTARD), (60, 48, LEAF)]:
            rounded_rect(c, x, 72 - h, 14, h, 3)
            c.set_source_rgb(*hex_rgb(col))
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.set_line_width(3.5)
            c.stroke()

    icon_badge("tab_build", TERRA, draw_build)
    icon_badge("tab_stock", COBALT, draw_stock)
    icon_badge("tab_staff", LEAF, draw_staff)
    icon_badge("tab_depts", PLUM, draw_depts)
    icon_badge("tab_goals", MUSTARD, draw_goals)
    icon_badge("btn_settings", UMBER, draw_gear)
    icon_badge("btn_finance", "#3E6B48", draw_finance)

    # 34 Unique Achievement Badges (distinct hue + motif per category)
    badge_specs = [
        ("open_for_business", TERRA, "door"),
        ("first_stock_up", WOOD_L, "box"),
        ("youre_hired", LEAF, "person"),
        ("breaking_ground", MUSTARD, "brick"),
        ("making_a_living", LEAF, "coin"),
        ("packed_house", COBALT, "crowd"),
        ("fully_automated", PLUM, "gear"),
        ("retail_giant", MUSTARD, "star"),
        ("from_nothing_to_everything", TERRA, "crown"),
        ("corner_grown", "#C87D4B", "brick"),
        ("neighborhood_fixture", LEAF, "door"),
        ("full_supermarket", COBALT, "crown"),
        ("hypermarket_era", PLUM, "crown"),
        ("produce_fresh", "#54A84E", "leaf"),
        ("bakery_warmth", "#D9913B", "star"),
        ("frozen_empire", "#4E9EC9", "diamond"),
        ("deli_delight", TERRA, "coin"),
        ("butcher_craft", "#B84747", "diamond"),
        ("electronics_hub", "#3F51B5", "gear"),
        ("fashion_floor", "#9B5BA8", "diamond"),
        ("pharmacy_trust", "#2D8A78", "leaf"),
        ("furniture_showroom", WOOD_R, "box"),
        ("garden_oasis", LEAF, "leaf"),
        ("food_court_buzz", MUSTARD, "star"),
        ("all_departments", PLUM, "crown"),
        ("full_team", COBALT, "person"),
        ("park_and_shop", "#5A6570", "brick"),
        ("dock_master", MUSTARD, "box"),
        ("clean_sweep", "#48A6C7", "diamond"),
        ("five_star_service", MUSTARD, "star"),
        ("hundred_thousand_club", LEAF, "coin"),
        ("millionaire_grocer", MUSTARD, "crown"),
        ("night_owl_return", PLUM, "gear"),
        ("secret_bargain", TERRA, "coin"),
    ]
    for aid, bg, motif in badge_specs:
        s, c = new_ctx(192, 192)
        c.scale(2.0, 2.0)
        # Octagonal retail seal badge
        c.new_path()
        for i in range(8):
            ang = math.pi / 8 + i * math.pi / 4
            px = 48 + math.cos(ang) * 41
            py = 48 + math.sin(ang) * 41
            if i == 0:
                c.move_to(px, py)
            else:
                c.line_to(px, py)
        c.close_path()
        c.set_source_rgb(*hex_rgb(bg))
        c.fill_preserve()
        c.set_source_rgb(*hex_rgb(INK))
        c.set_line_width(4.5)
        c.stroke()
        # Inner cream ring
        c.set_source_rgba(*hex_rgba(CREAM, 0.35))
        c.set_line_width(3.0)
        c.arc(48, 48, 30, 0, 2 * math.pi)
        c.stroke()
        # Motif
        c.set_source_rgb(*hex_rgb(CREAM))
        c.set_line_width(3.6)
        if motif == "star" or motif == "crown":
            pts = 5 if motif == "star" else 3
            if motif == "star":
                c.new_path()
                for i in range(10):
                    ang = -math.pi / 2 + i * math.pi / 5
                    rad = 22 if i % 2 == 0 else 10
                    px, py = 48 + math.cos(ang) * rad, 49 + math.sin(ang) * rad
                    c.move_to(px, py) if i == 0 else c.line_to(px, py)
                c.close_path()
            else:
                c.new_path()
                c.move_to(26, 62)
                c.line_to(26, 36)
                c.line_to(38, 46)
                c.line_to(48, 28)
                c.line_to(58, 46)
                c.line_to(70, 36)
                c.line_to(70, 62)
                c.close_path()
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        elif motif == "coin":
            c.arc(48, 48, 20, 0, 2 * math.pi)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
            c.arc(48, 48, 12, 0, 2 * math.pi)
            c.set_source_rgb(*hex_rgb(bg))
            c.stroke()
        elif motif == "box":
            iso_box(c, 48, 66, 18, 9, 18, 9, 20, CREAM, LINEN, SAND, ink_w=3.2)
        elif motif == "leaf":
            c.new_path()
            c.move_to(30, 64)
            c.curve_to(28, 34, 58, 26, 68, 32)
            c.curve_to(70, 56, 48, 70, 30, 64)
            c.close_path()
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        elif motif == "diamond":
            diamond(c, 48, 48, 20, 24)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        elif motif == "door":
            rounded_rect(c, 32, 24, 32, 46, 5)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
            c.set_source_rgb(*hex_rgb(bg))
            c.rectangle(38, 30, 20, 16)
            c.fill()
            c.set_source_rgb(*hex_rgb(MUSTARD))
            c.arc(57, 50, 3.2, 0, 2 * math.pi)
            c.fill()
        elif motif == "person":
            c.arc(48, 36, 11, 0, 2 * math.pi)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
            rounded_rect(c, 28, 50, 40, 20, 10)
            c.set_source_rgb(*hex_rgb(CREAM))
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        elif motif == "crowd":
            for ox, oy in [(-15, 2), (15, 2), (0, -4)]:
                c.set_source_rgb(*hex_rgb(CREAM))
                c.arc(48 + ox, 38 + oy, 8.5, 0, 2 * math.pi)
                c.fill_preserve()
                c.set_source_rgb(*hex_rgb(INK))
                c.set_line_width(2.6)
                c.stroke()
                rounded_rect(c, 36 + ox, 48 + oy, 24, 17, 7)
                c.set_source_rgb(*hex_rgb(CREAM))
                c.fill_preserve()
                c.set_source_rgb(*hex_rgb(INK))
                c.stroke()
        elif motif == "brick":
            for rx, ry in [(25, 34), (49, 34), (33, 50)]:
                rounded_rect(c, rx, ry, 22, 13, 2)
                c.set_source_rgb(*hex_rgb(CREAM))
                c.fill_preserve()
                c.set_source_rgb(*hex_rgb(INK))
                c.set_line_width(2.6)
                c.stroke()
        elif motif == "gear":
            c.new_path()
            for i in range(16):
                ang = i * math.pi / 8
                rad = 22 if i % 2 == 0 else 15
                px, py = 48 + math.cos(ang) * rad, 48 + math.sin(ang) * rad
                c.move_to(px, py) if i == 0 else c.line_to(px, py)
            c.close_path()
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
            c.set_source_rgb(*hex_rgb(bg))
            c.arc(48, 48, 7.5, 0, 2 * math.pi)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        else:
            rounded_rect(c, 30, 30, 36, 36, 10)
            c.fill_preserve()
            c.set_source_rgb(*hex_rgb(INK))
            c.stroke()
        save_surf(s, os.path.join(OUT_ACH, f"{aid}.png"))


if __name__ == "__main__":
    gen_floors()
    gen_walls_and_props()
    gen_fixtures()
    gen_characters()
    gen_props_and_icons()
    print("Generated all world sprites, UI icons, and 34 achievement badges!")
