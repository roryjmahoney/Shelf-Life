class_name ProfitChartControl
extends Control

## Custom _draw() 7-day Revenue vs Profit bar chart for the Finance Ledger modal.

var history: Array[Dictionary] = []

func set_history(data: Array[Dictionary]) -> void:
	history = data
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 40.0:
		return
	draw_rect(Rect2(0, 0, w, h), Color("#EFE5D2"))
	draw_rect(Rect2(0, 0, w, h), Color("#261E1B"), false, 2.5)

	if history.is_empty():
		var f: Font = ThemeBuilder.font_body()
		if f != null:
			draw_string(f, Vector2(0, h * 0.55), "Close Day 1 to chart revenue & profit", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color("#6E5D53"))
		return

	var max_val: float = 100.0
	for item: Dictionary in history:
		max_val = maxf(max_val, float(item.get("revenue", 0.0)))
		max_val = maxf(max_val, absf(float(item.get("profit", 0.0))))

	var pad_x: float = 24.0
	var pad_b: float = 34.0
	var pad_t: float = 18.0
	var plot_h: float = h - pad_b - pad_t
	var count: int = mini(history.size(), 7)
	var start_idx: int = history.size() - count
	var slot_w: float = (w - pad_x * 2.0) / float(maxi(1, count))
	var f_lbl: Font = ThemeBuilder.font_body()

	for i: int in range(count):
		var item: Dictionary = history[start_idx + i]
		var rev: float = float(item.get("revenue", 0.0))
		var prof: float = float(item.get("profit", 0.0))
		var x0: float = pad_x + float(i) * slot_w
		var bw: float = minf(26.0, slot_w * 0.34)
		var base_y: float = h - pad_b

		var rh: float = maxf(4.0, (rev / max_val) * plot_h)
		draw_rect(Rect2(x0 + slot_w * 0.5 - bw - 2, base_y - rh, bw, rh), Color("#2E6F9E"))
		draw_rect(Rect2(x0 + slot_w * 0.5 - bw - 2, base_y - rh, bw, rh), Color("#261E1B"), false, 2.0)

		var ph: float = maxf(4.0, (maxf(0.0, prof) / max_val) * plot_h)
		var pc: Color = Color("#3B8C52") if prof >= 0.0 else Color("#D95338")
		draw_rect(Rect2(x0 + slot_w * 0.5 + 2, base_y - ph, bw, ph), pc)
		draw_rect(Rect2(x0 + slot_w * 0.5 + 2, base_y - ph, bw, ph), Color("#261E1B"), false, 2.0)

		if f_lbl != null:
			draw_string(f_lbl, Vector2(x0, h - 10), "D%d" % int(item.get("day", i + 1)), HORIZONTAL_ALIGNMENT_CENTER, slot_w, 16, Color("#261E1B"))
