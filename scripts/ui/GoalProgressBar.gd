class_name GoalProgressBar
extends Control
## Animated cumulative campaign target meter.  Earlier mine earnings remain
## visible and useful, while each level advances the target threshold.

var current_amount: int = 0
var target_amount: int = 1
var reached: bool = false
var pulse_time: float = 0.0
var visual_time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _process(delta: float) -> void:
	visual_time += delta
	pulse_time = maxf(0.0, pulse_time - delta)
	queue_redraw()

func set_progress(new_amount: int, new_target: int, is_reached: bool) -> void:
	current_amount = maxi(0, new_amount)
	target_amount = maxi(1, new_target)
	reached = is_reached
	queue_redraw()

func play_reached() -> void:
	pulse_time = 0.72
	queue_redraw()

func _draw() -> void:
	var progress: float = clampf(float(current_amount) / float(target_amount), 0.0, 1.0)
	var pulse: float = sin((1.0 - pulse_time / 0.72) * PI) if pulse_time > 0.0 else 0.0
	var background_style: StyleBoxFlat = StyleBoxFlat.new()
	background_style.bg_color = Color(0.22, 0.12, 0.055, 0.68)
	background_style.border_color = Color("8e5e25")
	background_style.set_border_width_all(2)
	background_style.set_corner_radius_all(10)
	draw_style_box(background_style, Rect2(0.0, 0.0, size.x, size.y))
	var inner_rect: Rect2 = Rect2(4.0, 4.0, size.x - 8.0, size.y - 8.0)
	var fill_width: float = inner_rect.size.x * progress
	if fill_width > 1.0:
		var fill_color: Color = Color("65c85f") if not reached else Color("50df83")
		draw_rect(Rect2(inner_rect.position, Vector2(fill_width, inner_rect.size.y)), Color(fill_color, 0.90 + pulse * 0.10), true)
		draw_rect(Rect2(inner_rect.position + Vector2(0.0, 1.0), Vector2(fill_width, 3.0)), Color(1.0, 1.0, 0.65, 0.50), true)
	for marker_index: int in range(1, 4):
		var marker_x: float = inner_rect.position.x + inner_rect.size.x * float(marker_index) / 4.0
		draw_line(Vector2(marker_x, 5.0), Vector2(marker_x, size.y - 5.0), Color(1.0, 0.94, 0.70, 0.22), 1.0)
	var status_text: String = "已达标 · 继续淘金" if reached else "还差 $%d" % maxi(0, target_amount - current_amount)
	draw_string(ThemeDB.fallback_font, Vector2(0.0, size.y - 5.0), status_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("fff6d1"))
