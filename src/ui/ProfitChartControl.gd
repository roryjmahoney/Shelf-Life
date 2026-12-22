class_name ProfitChartControl
extends Control

## Custom _draw() 7-day Revenue vs Profit bar chart for the Finance Ledger modal.
## Scales all padding, strokes, bar widths, and typography using UIScale dp/sp.

var history: Array[Dictionary] = []

func set_history(data: Array[Dictionary]) -> void:
	history = data
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 40.0:
		return
	var stroke_w: float = maxf(2.0, UIScale.dpf(1.8))
	draw_rect(Rect2(0, 0, w, h), Color("#EFE5D2"))
	draw_rect(Rect2(0, 0, w, h), Color("#261E1B"), false, stroke_w)

	if history.is_empty():
		var f: Font = ThemeBuilder.font_body()
		if f != null:
			var empty_sp: int = UIScale.sp(12.5)
			draw_string(f, Vector2(UIScale.dpf(8.0), h * 0.54), "Close Day 1 to chart revenue & profit", HORIZONTAL_ALIGNMENT_CENTER, w - UIScale.dpf(16.0), empty_sp, Color("#6E5D53"))
		return

	var max_val: float = 100.0
	for item: Dictionary in history:
		max_val = maxf(max_val, float(item.get("revenue", 0.0)))
		max_val = maxf(max_val, absf(float(item.get("profit", 0.0))))

	var pad_x: float = UIScale.dpf(14.0)
	var pad_b: float = UIScale.dpf(26.0)
	var pad_t: float = UIScale.dpf(12.0)
	var plot_h: float = maxf(20.0, h - pad_b - pad_t)
	var count: int = mini(history.size(), 7)
	var start_idx: int = history.size() - count
	var slot_w: float = (w - pad_x * 2.0) / float(maxi(1, count))
	var f_lbl: Font = ThemeBuilder.font_body()
	var bar_stroke: float = maxf(1.5, UIScale.dpf(1.2))
	var lbl_sp: int = UIScale.sp(11.0)
	var gap: float = maxf(1.5, UIScale.dpf(1.5))

	for i: int in range(count):
		var item: Dictionary = history[start_idx + i]
		var rev: float = float(item.get("revenue", 0.0))
		var prof: float = float(item.get("profit", 0.0))
		var x0: float = pad_x + float(i) * slot_w
		var bw: float = minf(UIScale.dpf(18.0), slot_w * 0.34)
		var base_y: float = h - pad_b

		var rh: float = maxf(UIScale.dpf(3.0), (rev / max_val) * plot_h)
		draw_rect(Rect2(x0 + slot_w * 0.5 - bw - gap, base_y - rh, bw, rh), Color("#2E6F9E"))
		draw_rect(Rect2(x0 + slot_w * 0.5 - bw - gap, base_y - rh, bw, rh), Color("#261E1B"), false, bar_stroke)

		var ph: float = maxf(UIScale.dpf(3.0), (maxf(0.0, prof) / max_val) * plot_h)
		var pc: Color = Color("#3B8C52") if prof >= 0.0 else Color("#D95338")
		draw_rect(Rect2(x0 + slot_w * 0.5 + gap, base_y - ph, bw, ph), pc)
		draw_rect(Rect2(x0 + slot_w * 0.5 + gap, base_y - ph, bw, ph), Color("#261E1B"), false, bar_stroke)

		if f_lbl != null:
			draw_string(f_lbl, Vector2(x0, h - UIScale.dpf(8.0)), "D%d" % int(item.get("day", i + 1)), HORIZONTAL_ALIGNMENT_CENTER, slot_w, lbl_sp, Color("#261E1B"))
