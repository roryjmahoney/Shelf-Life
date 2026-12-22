class_name DynamicEventSystem
extends RefCounted

## Rotates dynamic supermarket events (Weekend Rush, Wholesale Flash Sale,
## Harvest Spotlight, Bakery Morning, Holiday Wave, Regional Shortage, etc.).

signal event_started(ev: Dictionary)
signal event_ended(ev_id: String)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func tick(state: StoreState, dt: float, event_defs: Array) -> void:
	if not state.active_event.is_empty():
		var rem: float = float(state.active_event.get("remaining", 0.0)) - dt
		if rem <= 0.0:
			var ended_id: String = str(state.active_event.get("id", ""))
			state.active_event = {}
			state.event_cooldown_sec = _rng.randf_range(42.0, 68.0)
			event_ended.emit(ended_id)
		else:
			state.active_event["remaining"] = rem
		return

	state.event_cooldown_sec -= dt
	if state.event_cooldown_sec <= 0.0 and not event_defs.is_empty():
		trigger_random_event(state, event_defs)

func trigger_random_event(state: StoreState, event_defs: Array) -> void:
	var candidates: Array[Dictionary] = []
	for item: Variant in event_defs:
		var ev: Dictionary = item as Dictionary
		var focus: String = str(ev.get("focus_dept", ""))
		if focus == "" or state.unlocked_departments.has(focus):
			candidates.append(ev)
	if candidates.is_empty():
		candidates.append(event_defs[0] as Dictionary)
	var chosen: Dictionary = candidates[_rng.randi() % candidates.size()].duplicate(true)
	chosen["remaining"] = float(chosen.get("duration_sec", 60.0))
	state.active_event = chosen
	event_started.emit(chosen)

func get_traffic_mult(state: StoreState) -> float:
	if state.active_event.is_empty():
		return 1.0
	return float(state.active_event.get("traffic_mult", 1.0))

func get_price_mult(state: StoreState) -> float:
	if state.active_event.is_empty():
		return 1.0
	return float(state.active_event.get("price_mult", 1.0))

func get_wholesale_mult(state: StoreState) -> float:
	if state.active_event.is_empty():
		return 1.0
	return float(state.active_event.get("wholesale_mult", 1.0))
