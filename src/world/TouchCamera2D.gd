class_name TouchCamera2D
extends Camera2D

## Smooth mobile camera controller with single-finger drag + inertia,
## two-finger pinch-to-zoom, mouse wheel zoom, and 14px tap-vs-drag disambiguation.

signal world_tapped(world_pos: Vector2)

const MIN_ZOOM: float = 0.38
const MAX_ZOOM: float = 1.45

var _touches: Dictionary = {} # touch_index -> screen_pos
var _dragging: bool = false
var _drag_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _velocity: Vector2 = Vector2.ZERO
var _pinch_dist: float = 0.0
var _target_zoom: float = 0.92
var _tweening_focus: bool = false
var _focus_target: Vector2 = Vector2.ZERO

func _tap_threshold() -> float:
	return float(UIScale.real_dp(10.0))

func _effective_zoom(logical_z: float) -> float:
	return logical_z * UIScale.get_world_scale_factor()

func _ready() -> void:
	enabled = true
	var ez: float = _effective_zoom(_target_zoom)
	zoom = Vector2(ez, ez)
	limit_smoothed = true
	# Center immediately on the starter Tiny Corner Store (27.5, 47.0)
	position = IsoMath.grid_to_screen(27.5, 47.0)
	get_viewport().size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	# Re-apply density-normalized zoom on hardware resize (never triggered by user_scale alone)
	var ez: float = _effective_zoom(_target_zoom)
	zoom = Vector2(ez, ez)

func focus_on_grid(gx: float, gy: float, target_z: float = -1.0) -> void:
	_focus_target = IsoMath.grid_to_screen(gx, gy)
	_tweening_focus = true
	if target_z > 0.0:
		_target_zoom = clampf(target_z, MIN_ZOOM, MAX_ZOOM)

func snap_to_grid(gx: float, gy: float, z: float) -> void:
	_tweening_focus = false
	_velocity = Vector2.ZERO
	position = IsoMath.grid_to_screen(gx, gy)
	_target_zoom = clampf(z, MIN_ZOOM, MAX_ZOOM)
	var ez: float = _effective_zoom(_target_zoom)
	zoom = Vector2(ez, ez)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			_touches[te.index] = te.position
			if _touches.size() == 1:
				_dragging = true
				_drag_moved = false
				_press_pos = te.position
				_last_pos = te.position
				_velocity = Vector2.ZERO
				_tweening_focus = false
			elif _touches.size() == 2:
				var keys: Array = _touches.keys()
				_pinch_dist = (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]] as Vector2)
		else:
			if _touches.size() == 1 and not _drag_moved:
				var wp: Vector2 = get_canvas_transform().affine_inverse() * te.position
				world_tapped.emit(wp)
			_touches.erase(te.index)
			if _touches.is_empty():
				_dragging = false
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		_touches[de.index] = de.position
		if _touches.size() == 1:
			if de.position.distance_to(_press_pos) > _tap_threshold():
				_drag_moved = true
			var delta: Vector2 = (de.position - _last_pos) / zoom
			position -= delta
			_velocity = -delta * 10.0
			_last_pos = de.position
			_tweening_focus = false
		elif _touches.size() >= 2:
			_drag_moved = true
			var keys: Array = _touches.keys()
			var d: float = (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]] as Vector2)
			if _pinch_dist > 1.0:
				var factor: float = d / _pinch_dist
				_target_zoom = clampf(_target_zoom * factor, MIN_ZOOM, MAX_ZOOM)
			_pinch_dist = d
			_tweening_focus = false
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom * 1.12, MIN_ZOOM, MAX_ZOOM)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom / 1.12, MIN_ZOOM, MAX_ZOOM)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_press_pos = mb.position
				_last_pos = mb.position
				_velocity = Vector2.ZERO
				_tweening_focus = false
			else:
				if not _drag_moved:
					var wp: Vector2 = get_canvas_transform().affine_inverse() * mb.position
					world_tapped.emit(wp)
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.position.distance_to(_press_pos) > _tap_threshold():
			_drag_moved = true
		var delta: Vector2 = (mm.position - _last_pos) / zoom
		position -= delta
		_velocity = -delta * 10.0
		_last_pos = mm.position

func _process(delta: float) -> void:
	var ez: float = _effective_zoom(_target_zoom)
	zoom = zoom.lerp(Vector2(ez, ez), minf(1.0, delta * 12.0))
	if _tweening_focus:
		position = position.lerp(_focus_target, minf(1.0, delta * 6.5))
		if position.distance_to(_focus_target) < 4.0:
			_tweening_focus = false
	elif not _dragging and _velocity.length() > 8.0:
		position += _velocity * delta
		_velocity *= pow(0.08, delta)

	# Soft clamp to the 56x56 property diamond bounds
	var center_min: Vector2 = IsoMath.grid_to_screen(0.0, 56.0)
	var center_max: Vector2 = IsoMath.grid_to_screen(56.0, 0.0)
	var top_pt: Vector2 = IsoMath.grid_to_screen(0.0, 0.0)
	var bot_pt: Vector2 = IsoMath.grid_to_screen(56.0, 56.0)
	position.x = clampf(position.x, center_min.x * 0.85, center_max.x * 0.85)
	position.y = clampf(position.y, top_pt.y + 120.0, bot_pt.y - 80.0)
