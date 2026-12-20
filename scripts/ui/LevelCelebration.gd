class_name LevelCelebration
extends Control
## Short, non-interactive level-clear ceremony shown before the merchant shop.

signal finished

const YIER_IDLE: Texture2D = preload("res://assets/characters/yier_idle.png")
const BUBU_IDLE: Texture2D = preload("res://assets/characters/bubu_idle.png")
const DURATION: float = 3.1

var elapsed: float = 0.0
var active: bool = false
var yier_icon: TextureRect = TextureRect.new()
var bubu_icon: TextureRect = TextureRect.new()
var title_label: Label = Label.new()
var rank_label: Label = Label.new()
var result_label: Label = Label.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	build_content()

func build_content() -> void:
	for icon_data: Dictionary in [
		{"node": yier_icon, "texture": YIER_IDLE, "position": Vector2(485.0, 390.0)},
		{"node": bubu_icon, "texture": BUBU_IDLE, "position": Vector2(1195.0, 390.0)},
	]:
		var icon: TextureRect = icon_data["node"] as TextureRect
		icon.texture = icon_data["texture"] as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = icon_data["position"] as Vector2
		icon.size = Vector2(240.0, 240.0)
		icon.pivot_offset = icon.size * 0.5
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
	configure_label(title_label, 54, Color("fff3a5"), Vector2(560.0, 236.0), Vector2(800.0, 76.0))
	configure_label(rank_label, 34, Color("80f0b0"), Vector2(690.0, 318.0), Vector2(540.0, 58.0))
	configure_label(result_label, 28, Color("fff4d4"), Vector2(590.0, 674.0), Vector2(740.0, 110.0))
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func configure_label(label: Label, font_size: int, color: Color, label_position: Vector2, label_size: Vector2) -> void:
	label.position = label_position
	label.size = label_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.01, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)

func show_result(level_number: int, level_income: int, level_goal: int, total_income: int, starting_income: int) -> void:
	elapsed = 0.0
	active = true
	visible = true
	set_process(true)
	var over_goal: int = maxi(0, total_income - level_goal)
	var required_new_income: int = maxi(1, level_goal - starting_income)
	var completion_ratio: float = float(level_income) / float(required_new_income)
	var rank_text: String = "漂亮达标！"
	if completion_ratio >= 1.35:
		rank_text = "皇冠丰收！"
	elif completion_ratio >= 1.15:
		rank_text = "黄金超额！"
	title_label.text = "第 %d 关完成！" % level_number
	rank_label.text = "★  %s  ★" % rank_text
	result_label.text = "本关新收入  $%d     累计超额  +$%d\n探险累计  $%d / $%d" % [level_income, over_goal, total_income, level_goal]
	modulate = Color(1.0, 1.0, 1.0, 0.0)
	queue_redraw()

func hide_result() -> void:
	active = false
	visible = false
	set_process(false)

func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	var entrance: float = clampf(elapsed / 0.34, 0.0, 1.0)
	var exit_alpha: float = clampf((DURATION - elapsed) / 0.38, 0.0, 1.0)
	modulate = Color(1.0, 1.0, 1.0, minf(entrance, exit_alpha))
	var bounce: float = absf(sin(elapsed * 5.8)) * 17.0 * minf(1.0, elapsed * 2.0)
	yier_icon.position.y = 390.0 - bounce
	bubu_icon.position.y = 390.0 - absf(sin(elapsed * 5.8 + 0.9)) * 17.0 * minf(1.0, elapsed * 2.0)
	yier_icon.rotation = sin(elapsed * 5.8) * 0.045
	bubu_icon.rotation = -sin(elapsed * 5.8 + 0.9) * 0.045
	var title_pulse: float = 1.0 + sin(elapsed * 4.0) * 0.025
	title_label.scale = Vector2.ONE * title_pulse
	title_label.pivot_offset = title_label.size * 0.5
	queue_redraw()
	if elapsed >= DURATION:
		hide_result()
		finished.emit()

func _draw() -> void:
	if not active:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.018, 0.035, 0.77), true)
	draw_circle(Vector2(960.0, 515.0), 430.0, Color(0.18, 0.10, 0.03, 0.72))
	draw_circle(Vector2(960.0, 515.0), 390.0, Color(0.52, 0.30, 0.08, 0.30))
	draw_arc(Vector2(960.0, 515.0), 400.0, 0.0, TAU, 80, Color(1.0, 0.82, 0.31, 0.76), 5.0)
	for ray_index: int in range(16):
		var ray_angle: float = TAU * float(ray_index) / 16.0 + elapsed * 0.08
		var ray_start: Vector2 = Vector2(960.0, 515.0) + Vector2(cos(ray_angle), sin(ray_angle)) * 410.0
		var ray_end: Vector2 = Vector2(960.0, 515.0) + Vector2(cos(ray_angle), sin(ray_angle)) * 465.0
		draw_line(ray_start, ray_end, Color(1.0, 0.78, 0.28, 0.30), 4.0)
	for confetti_index: int in range(28):
		var confetti_x: float = 270.0 + float((confetti_index * 197) % 1380)
		var fall: float = fmod(float(confetti_index * 67) + elapsed * (70.0 + float(confetti_index % 4) * 14.0), 720.0)
		var confetti_y: float = 205.0 + fall
		var confetti_color: Color = Color("ffd75e") if confetti_index % 3 == 0 else (Color("67e7d9") if confetti_index % 3 == 1 else Color("ff8e9f"))
		draw_rect(Rect2(confetti_x, confetti_y, 7.0, 13.0), confetti_color, true)
	draw_rect(Rect2(580.0, 650.0, 760.0, 150.0), Color(0.08, 0.16, 0.18, 0.90), true)
	draw_rect(Rect2(580.0, 650.0, 760.0, 150.0), Color(0.45, 0.90, 0.79, 0.75), false, 3.0)
