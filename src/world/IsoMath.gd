class_name IsoMath
extends RefCounted

## Canonical isometric coordinate conversion matching PyCairo sprite anchors:
## TILE_W = 128, TILE_H = 64
##   nw edge -> (-1,  0)
##   ne edge -> ( 0, -1)
##   sw edge -> ( 0, +1)
##   se edge -> (+1,  0)

const TILE_W: float = 128.0
const TILE_H: float = 64.0
const HALF_W: float = 64.0
const HALF_H: float = 32.0

static func grid_to_screen(gx: float, gy: float) -> Vector2:
	return Vector2((gx - gy) * HALF_W, (gx + gy) * HALF_H)

static func screen_to_grid(pos: Vector2) -> Vector2i:
	var gx: float = (pos.x / HALF_W + pos.y / HALF_H) * 0.5
	var gy: float = (pos.y / HALF_H - pos.x / HALF_W) * 0.5
	return Vector2i(int(round(gx)), int(round(gy)))
