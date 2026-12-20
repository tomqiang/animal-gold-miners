class_name DepthMeter
extends Control
## Non-interactive depth legend placed outside the catchable field.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var panel: StyleBoxFlat = StyleBoxFlat.new()
	panel.bg_color = Color(0.035, 0.07, 0.11, 0.42)
	panel.border_color = Color(0.50, 0.82, 0.83, 0.38)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(18)
	draw_style_box(panel, Rect2(0.0, 0.0, size.x, size.y))
	var line_x: float = 31.0
	draw_line(Vector2(line_x, 55.0), Vector2(line_x, size.y - 48.0), Color(0.70, 0.91, 0.88, 0.56), 3.0)
	var markers: Array[float] = [70.0, 190.0, 325.0, 468.0]
	var labels: Array[String] = ["浅层", "+8%", "+15%", "深层 +22%"]
	for marker_index: int in range(markers.size()):
		var marker_y: float = markers[marker_index]
		draw_circle(Vector2(line_x, marker_y), 6.0, Color("8ee5cf"))
		draw_line(Vector2(line_x, marker_y), Vector2(45.0, marker_y), Color(0.70, 0.91, 0.88, 0.50), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(49.0, marker_y + 6.0), labels[marker_index], HORIZONTAL_ALIGNMENT_LEFT, size.x - 53.0, 14, Color("d9f7ec"))
