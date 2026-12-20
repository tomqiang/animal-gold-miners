class_name DynamiteCounter
extends Control
## Animated dynamite inventory badge, drawn procedurally for crisp 4K UI.

var count: int = 0
var pulse_time: float = 0.0
var visual_time: float = 0.0
var accent_color: Color = Color("ffcf62")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(125.0, 58.0)
	queue_redraw()

func _process(delta: float) -> void:
	visual_time += delta
	pulse_time = maxf(0.0, pulse_time - delta)
	queue_redraw()

func configure(new_accent_color: Color) -> void:
	accent_color = new_accent_color
	queue_redraw()

func set_count(new_count: int) -> void:
	count = maxi(0, new_count)
	queue_redraw()

func play_use() -> void:
	pulse_time = 0.52
	queue_redraw()

func _draw() -> void:
	var use_progress: float = 1.0 - pulse_time / 0.52 if pulse_time > 0.0 else 1.0
	var pulse_scale: float = 1.0 + sin(use_progress * PI) * 0.16 if pulse_time > 0.0 else 1.0
	var card: StyleBoxFlat = StyleBoxFlat.new()
	card.bg_color = Color(0.22, 0.12, 0.08, 0.52)
	card.border_color = Color(accent_color, 0.72)
	card.set_border_width_all(2)
	card.set_corner_radius_all(15)
	draw_style_box(card, Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0))
	draw_set_transform(Vector2(35.0, 31.0), 0.0, Vector2.ONE * pulse_scale)
	draw_dynamite_icon()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var count_color: Color = Color("fff1bd") if count > 0 else Color("bca99b")
	draw_string(ThemeDB.fallback_font, Vector2(63.0, 40.0), "× %d" % count, HORIZONTAL_ALIGNMENT_LEFT, 54.0, 23, count_color)

func draw_dynamite_icon() -> void:
	for stick_index: int in range(2):
		var offset: Vector2 = Vector2(-10.0 + float(stick_index) * 11.0, 2.0 - float(stick_index) * 3.0)
		draw_rect(Rect2(offset + Vector2(-5.5, -17.0), Vector2(11.0, 34.0)), Color("d84435"), true)
		draw_rect(Rect2(offset + Vector2(-3.5, -14.0), Vector2(3.2, 27.0)), Color(1.0, 0.48, 0.33, 0.68), true)
		draw_line(offset + Vector2(-5.0, -13.0), offset + Vector2(5.0, -13.0), Color("742a28"), 2.0)
		draw_line(offset + Vector2(-5.0, 13.0), offset + Vector2(5.0, 13.0), Color("742a28"), 2.0)
	var fuse_end: Vector2 = Vector2(12.0, -24.0)
	draw_polyline(PackedVector2Array([Vector2(4.0, -15.0), Vector2(7.0, -19.0), fuse_end]), Color("5b4231"), 2.5)
	var spark_alpha: float = 0.58 + sin(visual_time * 11.0) * 0.25
	draw_circle(fuse_end, 4.2, Color(1.0, 0.84, 0.25, spark_alpha))
	draw_line(fuse_end - Vector2(6.0, 0.0), fuse_end + Vector2(6.0, 0.0), Color(1.0, 0.92, 0.54, spark_alpha), 1.4)
	draw_line(fuse_end - Vector2(0.0, 6.0), fuse_end + Vector2(0.0, 6.0), Color(1.0, 0.92, 0.54, spark_alpha), 1.4)
