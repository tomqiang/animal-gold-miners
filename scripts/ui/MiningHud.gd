class_name MiningHud
extends CanvasLayer
## Classic Gold Miner-inspired HUD.  It is deliberately simple and high
## contrast so score, goal, timer and exit controls are readable at 4K.

signal exit_requested
signal shop_choice_selected(choice: int)
signal shop_continue_requested
signal start_requested
signal duo_requested
signal settings_requested
signal settings_applied(values: Dictionary)
signal settings_cancelled
signal difficulty_selected(difficulty_id: String)
signal level_celebration_finished
signal overlay_action_pressed(action_id: String)
signal pause_requested
signal touch_dynamite_pressed(player_index: int)

const GOLD_ICON: Texture2D = preload("res://assets/items/gold_cluster.png")
const DIAMOND_ICON: Texture2D = preload("res://assets/items/diamond.png")
const MERCHANT_ICON: Texture2D = preload("res://assets/items/mine_merchant.png")
const YIER_IDLE: Texture2D = preload("res://assets/characters/yier_idle.png")
const BUBU_IDLE: Texture2D = preload("res://assets/characters/bubu_idle.png")
const MineShopCatalogScript: Script = preload("res://data/MineShopCatalog.gd")
const GoldMinerDifficultyScript: Script = preload("res://data/GoldMinerDifficulty.gd")
const DynamiteCounterScript: Script = preload("res://scripts/ui/DynamiteCounter.gd")
const GoalProgressBarScript: Script = preload("res://scripts/ui/GoalProgressBar.gd")
const DepthMeterScript: Script = preload("res://scripts/ui/DepthMeter.gd")
const LevelCelebrationScript: Script = preload("res://scripts/ui/LevelCelebration.gd")
const HeaderRopeConnectorScript: Script = preload("res://scripts/ui/HeaderRopeConnector.gd")

var money_caption: Label = Label.new()
var money_value: Label = Label.new()
var goal_caption: Label = Label.new()
var goal_value: Label = Label.new()
var timer_label: Label = Label.new()
var stage_label: Label = Label.new()
var p1_label: Label = Label.new()
var p2_label: Label = Label.new()
var toast_panel: Panel = Panel.new()
var toast_label: Label = Label.new()
var footer_label: Label = Label.new()
var exit_button: Button = Button.new()
var overlay: Panel = Panel.new()
var overlay_title: Label = Label.new()
var overlay_body: Label = Label.new()
var overlay_hint: Label = Label.new()
var menu_actions: Control = Control.new()
var start_button: Button = Button.new()
var settings_button: Button = Button.new()
var shop_backdrop: ColorRect = ColorRect.new()
var shop_panel: Panel = Panel.new()
var shop_wallet_label: Label = Label.new()
var shop_summary_label: Label = Label.new()
var shop_speech_label: Label = Label.new()
var shop_hint_label: Label = Label.new()
var shop_buttons: Array[Button] = []
var shop_continue_button: Button = Button.new()
var shop_total_income: int = 0
var shop_level_income: int = 0
var shop_level_goal: int = 1
var settings_backdrop: ColorRect = ColorRect.new()
var settings_panel: Panel = Panel.new()
var setting_controls: Dictionary = {}
var setting_default_values: Dictionary = {}
var settings_apply_button: Button = Button.new()
var settings_cancel_button: Button = Button.new()
var settings_reset_button: Button = Button.new()
var difficulty_actions: Control = Control.new()
var difficulty_buttons: Dictionary = {}
var difficulty_description_label: Label = Label.new()
var p1_dynamite_counter: Control
var p2_dynamite_counter: Control
var goal_progress_bar: Control
var depth_meter: Control
var objective_panel: Panel = Panel.new()
var objective_label: Label = Label.new()
var combo_panel: Panel = Panel.new()
var combo_label: Label = Label.new()
var combo_meter: ProgressBar = ProgressBar.new()
var event_panel: Panel = Panel.new()
var event_title: Label = Label.new()
var event_body: Label = Label.new()
var event_time: float = 0.0
var event_total_time: float = 0.0
var money_pulse_time: float = 0.0
var ui_time: float = 0.0
var timer_urgent: bool = false
var level_celebration: Control
var p1_portrait: TextureRect
var p2_portrait: TextureRect
var p1_pose_state: int = 0
var p2_pose_state: int = 0
var header_rope_connector: Control
var overlay_action_row: Control = Control.new()
var pause_button: Button = Button.new()
var touch_dynamite_buttons: Array[Button] = []
var duo_button: Button = Button.new()

func _ready() -> void:
	layer = 10
	build()
	build_extras()

func _process(delta: float) -> void:
	ui_time += delta
	animate_header_portrait(p1_portrait, p1_pose_state, Vector2(16.0, 13.0), 0.0)
	animate_header_portrait(p2_portrait, p2_pose_state, Vector2(148.0, 13.0), 0.8)
	sync_header_rope_grip(0, p1_portrait, Vector2(0.67, 0.70))
	sync_header_rope_grip(1, p2_portrait, Vector2(0.34, 0.69))
	money_pulse_time = maxf(0.0, money_pulse_time - delta)
	if money_pulse_time > 0.0:
		var pulse_progress: float = 1.0 - money_pulse_time / 0.34
		var scale_amount: float = 1.0 + sin(pulse_progress * PI) * 0.16
		money_value.scale = Vector2.ONE * scale_amount
		money_value.modulate = Color("fff6a8")
	else:
		money_value.scale = Vector2.ONE
		money_value.modulate = Color.WHITE
	if timer_urgent:
		var timer_pulse: float = 1.0 + (sin(ui_time * 7.5) * 0.5 + 0.5) * 0.055
		timer_label.scale = Vector2.ONE * timer_pulse
	else:
		timer_label.scale = Vector2.ONE
	if event_time > 0.0:
		event_time = maxf(0.0, event_time - delta)
		var entrance: float = clampf((event_total_time - event_time) / 0.28, 0.0, 1.0)
		var exit_alpha: float = clampf(event_time / 0.35, 0.0, 1.0)
		event_panel.modulate = Color(1.0, 1.0, 1.0, minf(entrance, exit_alpha))
		event_panel.scale = Vector2.ONE * lerpf(0.86, 1.0, entrance)
		if event_time <= 0.0:
			event_panel.visible = false

func animate_header_portrait(portrait: TextureRect, pose_state: int, base_position: Vector2, phase_offset: float) -> void:
	if portrait == null:
		return
	var bob: float = sin(ui_time * 2.7 + phase_offset) * 2.0
	var action_lift: float = 0.0
	var action_rotation: float = 0.0
	var action_scale: Vector2 = Vector2.ONE
	match pose_state:
		1:
			action_lift = 5.0
			action_rotation = sin(ui_time * 8.0 + phase_offset) * 0.025
			action_scale = Vector2(1.04, 0.97)
		2:
			action_lift = 9.0
			action_rotation = -0.045 if phase_offset < 0.5 else 0.045
			action_scale = Vector2(0.96, 1.05)
		4:
			action_lift = absf(sin(ui_time * 8.5 + phase_offset)) * 5.0
			action_rotation = sin(ui_time * 6.5 + phase_offset) * 0.035
			action_scale = Vector2(1.04, 0.97)
		3:
			action_rotation = sin(ui_time * 4.5 + phase_offset) * 0.018
	portrait.position = base_position + Vector2(0.0, bob - action_lift)
	portrait.rotation = action_rotation
	portrait.scale = action_scale

func sync_header_rope_grip(player_index: int, portrait: TextureRect, normalized_art_point: Vector2) -> void:
	if portrait == null or header_rope_connector == null:
		return
	# KEEP_ASPECT_CENTERED renders the square character sheet inside the portrait.
	# Resolve the attachment point through the animated Control transform so the
	# rope stays connected while the portrait bobs, stretches and rotates.
	var art_side: float = minf(portrait.size.x, portrait.size.y)
	var art_size: Vector2 = Vector2(art_side, art_side)
	var art_origin: Vector2 = (portrait.size - art_size) * 0.5
	var portrait_local_point: Vector2 = art_origin + Vector2(
		art_side * normalized_art_point.x,
		art_side * normalized_art_point.y
	)
	var global_grip_point: Vector2 = portrait.get_global_transform() * portrait_local_point
	var connector_grip_point: Vector2 = header_rope_connector.get_global_transform().affine_inverse() * global_grip_point
	header_rope_connector.call("set_grip_point", player_index, connector_grip_point)

func update_player_pose(player_index: int, texture: Texture2D, pose_state: int) -> void:
	var portrait: TextureRect = p1_portrait if player_index == 0 else p2_portrait
	if portrait != null:
		portrait.texture = texture
	if player_index == 0:
		p1_pose_state = pose_state
	else:
		p2_pose_state = pose_state
	if header_rope_connector != null:
		header_rope_connector.call("set_state", player_index, pose_state)

func make_style(fill: Color, border: Color, radius: int = 0, border_width: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.11, 0.06, 0.02, 0.30)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0.0, 3.0)
	return style

func style_label(label: Label, font_size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.18, 0.10, 0.03, 0.28))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)

func add_icon(parent: Control, texture: Texture2D, icon_position: Vector2, icon_size: Vector2) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = icon_position
	icon.size = icon_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

func build() -> void:
	var header_shadow: Panel = Panel.new()
	header_shadow.position = Vector2(0.0, 0.0)
	header_shadow.size = Vector2(1920.0, 238.0)
	header_shadow.add_theme_stylebox_override("panel", make_style(Color("6d421f"), Color("3d2512"), 0, 3))
	add_child(header_shadow)

	var header: Panel = Panel.new()
	header.position = Vector2(6.0, 6.0)
	header.size = Vector2(1908.0, 220.0)
	header.add_theme_stylebox_override("panel", make_style(Color("f4c94d"), Color("ffe48a"), 0, 2))
	header_shadow.add_child(header)
	var highlight: Panel = Panel.new()
	highlight.position = Vector2(8.0, 8.0)
	highlight.size = Vector2(1892.0, 7.0)
	highlight.add_theme_stylebox_override("panel", make_style(Color(1.0, 0.94, 0.66, 0.72), Color(1.0, 0.94, 0.66, 0.0), 0, 0))
	header.add_child(highlight)

	style_label(money_caption, 28, Color("5d3c1d"))
	money_caption.position = Vector2(38.0, 27.0)
	money_caption.size = Vector2(175.0, 44.0)
	money_caption.text = "累计成绩："
	header.add_child(money_caption)
	style_label(money_value, 37, Color("178d3e"))
	money_value.position = Vector2(218.0, 22.0)
	money_value.size = Vector2(290.0, 53.0)
	header.add_child(money_value)
	style_label(goal_caption, 31, Color("5d3c1d"))
	goal_caption.position = Vector2(38.0, 82.0)
	goal_caption.size = Vector2(210.0, 44.0)
	goal_caption.text = "累计进度："
	header.add_child(goal_caption)
	style_label(goal_value, 35, Color("b6681e"))
	goal_value.position = Vector2(253.0, 77.0)
	goal_value.size = Vector2(280.0, 50.0)
	header.add_child(goal_value)
	add_icon(header, GOLD_ICON, Vector2(474.0, 18.0), Vector2(72.0, 72.0))
	goal_progress_bar = GoalProgressBarScript.new() as Control
	goal_progress_bar.position = Vector2(38.0, 130.0)
	goal_progress_bar.size = Vector2(510.0, 28.0)
	header.add_child(goal_progress_bar)

	var divider_left: ColorRect = ColorRect.new()
	divider_left.color = Color("c08d31")
	divider_left.position = Vector2(568.0, 21.0)
	divider_left.size = Vector2(3.0, 185.0)
	header.add_child(divider_left)
	var p1_card: Panel = Panel.new()
	p1_card.position = Vector2(596.0, 13.0)
	p1_card.size = Vector2(294.0, 198.0)
	p1_card.add_theme_stylebox_override("panel", make_style(Color(0.12, 0.30, 0.34, 0.82), Color("73dae6"), 18, 2))
	header.add_child(p1_card)
	var p2_card: Panel = Panel.new()
	p2_card.position = Vector2(906.0, 13.0)
	p2_card.size = Vector2(294.0, 198.0)
	p2_card.add_theme_stylebox_override("panel", make_style(Color(0.32, 0.20, 0.22, 0.82), Color("e6a06d"), 18, 2))
	header.add_child(p2_card)
	p1_portrait = add_icon(p1_card, YIER_IDLE, Vector2(16.0, 13.0), Vector2(125.0, 155.0))
	p1_portrait.pivot_offset = p1_portrait.size * 0.5
	p2_portrait = add_icon(p2_card, BUBU_IDLE, Vector2(148.0, 13.0), Vector2(125.0, 155.0))
	p2_portrait.pivot_offset = p2_portrait.size * 0.5
	style_label(p1_label, 23, Color("d9fbff"))
	p1_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p1_label.position = Vector2(139.0, 20.0)
	p1_label.size = Vector2(145.0, 62.0)
	p1_card.add_child(p1_label)
	style_label(p2_label, 23, Color("ffe0cc"))
	p2_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p2_label.position = Vector2(8.0, 20.0)
	p2_label.size = Vector2(145.0, 62.0)
	p2_card.add_child(p2_label)
	p1_dynamite_counter = DynamiteCounterScript.new() as Control
	p1_dynamite_counter.position = Vector2(153.0, 83.0)
	p1_dynamite_counter.size = Vector2(125.0, 58.0)
	p1_dynamite_counter.call("configure", Color("72e7f4"))
	p1_card.add_child(p1_dynamite_counter)
	p2_dynamite_counter = DynamiteCounterScript.new() as Control
	p2_dynamite_counter.position = Vector2(14.0, 83.0)
	p2_dynamite_counter.size = Vector2(125.0, 58.0)
	p2_dynamite_counter.call("configure", Color("ffb56b"))
	p2_card.add_child(p2_dynamite_counter)
	var p1_hint: Label = Label.new()
	style_label(p1_hint, 15, Color("bdebf0"))
	p1_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p1_hint.position = Vector2(137.0, 151.0)
	p1_hint.size = Vector2(151.0, 30.0)
	p1_hint.text = "S 放钩 · W 炸药"
	p1_card.add_child(p1_hint)
	var p2_hint: Label = Label.new()
	style_label(p2_hint, 15, Color("ffd6bd"))
	p2_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p2_hint.position = Vector2(7.0, 151.0)
	p2_hint.size = Vector2(151.0, 30.0)
	p2_hint.text = "↓ 放钩 · ↑ 炸药"
	p2_card.add_child(p2_hint)
	var divider_right: ColorRect = ColorRect.new()
	divider_right.color = Color("c08d31")
	divider_right.position = Vector2(1223.0, 21.0)
	divider_right.size = Vector2(3.0, 185.0)
	header.add_child(divider_right)

	exit_button.position = Vector2(1278.0, 40.0)
	exit_button.size = Vector2(132.0, 88.0)
	exit_button.text = "返回\n主菜单"
	exit_button.add_theme_font_size_override("font_size", 22)
	exit_button.add_theme_color_override("font_color", Color("6a461c"))
	exit_button.add_theme_stylebox_override("normal", make_style(Color("ffd85a"), Color("cf9a27"), 22, 3))
	exit_button.add_theme_stylebox_override("hover", make_style(Color("ffe888"), Color("8c5e13"), 22, 3))
	exit_button.add_theme_stylebox_override("pressed", make_style(Color("e1ad34"), Color("754915"), 22, 3))
	exit_button.pressed.connect(_on_exit_pressed)
	header.add_child(exit_button)
	style_label(timer_label, 36, Color("d16624"))
	timer_label.position = Vector2(1450.0, 24.0)
	timer_label.size = Vector2(405.0, 49.0)
	timer_label.text = "时间：00:45"
	timer_label.pivot_offset = Vector2(170.0, 24.0)
	header.add_child(timer_label)
	style_label(stage_label, 31, Color("9c641e"))
	stage_label.position = Vector2(1455.0, 83.0)
	stage_label.size = Vector2(360.0, 42.0)
	header.add_child(stage_label)

	header_rope_connector = HeaderRopeConnectorScript.new() as Control
	header_rope_connector.position = Vector2.ZERO
	header_rope_connector.size = Vector2(1920.0, 250.0)
	add_child(header_rope_connector)

	objective_panel.position = Vector2(34.0, 164.0)
	objective_panel.size = Vector2(514.0, 48.0)
	objective_panel.add_theme_stylebox_override("panel", make_style(Color(0.06, 0.15, 0.19, 0.86), Color("79d9cf"), 18, 2))
	add_child(objective_panel)
	style_label(objective_label, 16, Color("e1fbf4"))
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objective_label.position = Vector2(15.0, 4.0)
	objective_label.size = Vector2(484.0, 40.0)
	objective_panel.add_child(objective_label)

	toast_panel.position = Vector2(1260.0, 160.0)
	toast_panel.size = Vector2(600.0, 49.0)
	toast_panel.add_theme_stylebox_override("panel", make_style(Color("442a17"), Color("f1c250"), 18, 2))
	add_child(toast_panel)
	style_label(toast_label, 17, Color("ffeeb4"))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.position = Vector2(18.0, 1.0)
	toast_label.size = Vector2(564.0, 45.0)
	toast_panel.add_child(toast_label)
	toast_panel.visible = false

	combo_panel.position = Vector2(1565.0, 207.0)
	combo_panel.size = Vector2(290.0, 32.0)
	combo_panel.add_theme_stylebox_override("panel", make_style(Color("173947"), Color("6ee9f5"), 18, 2))
	add_child(combo_panel)
	style_label(combo_label, 20, Color("bcf8ff"))
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.position = Vector2(12.0, -1.0)
	combo_label.size = Vector2(266.0, 23.0)
	combo_panel.add_child(combo_label)
	combo_meter.position = Vector2(24.0, 22.0)
	combo_meter.size = Vector2(242.0, 10.0)
	combo_meter.min_value = 0.0
	combo_meter.max_value = 4.2
	combo_meter.show_percentage = false
	combo_meter.add_theme_stylebox_override("background", make_style(Color("0c2029"), Color("315661"), 5, 1))
	combo_meter.add_theme_stylebox_override("fill", make_style(Color("70e9f5"), Color("d4fbff"), 5, 1))
	combo_panel.add_child(combo_meter)
	combo_panel.visible = false

	event_panel.position = Vector2(1260.0, 157.0)
	event_panel.size = Vector2(600.0, 54.0)
	event_panel.pivot_offset = event_panel.size * 0.5
	event_panel.add_theme_stylebox_override("panel", make_style(Color("5a3517"), Color("ffe37b"), 18, 3))
	add_child(event_panel)
	style_label(event_title, 20, Color("fff3a8"))
	event_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	event_title.position = Vector2(18.0, 7.0)
	event_title.size = Vector2(160.0, 37.0)
	event_panel.add_child(event_title)
	style_label(event_body, 16, Color("fff8db"))
	event_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	event_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	event_body.position = Vector2(175.0, 5.0)
	event_body.size = Vector2(407.0, 41.0)
	event_panel.add_child(event_body)
	event_panel.visible = false

	var footer_panel: Panel = Panel.new()
	footer_panel.position = Vector2(470.0, 1024.0)
	footer_panel.size = Vector2(980.0, 39.0)
	footer_panel.modulate = Color(1.0, 1.0, 1.0, 0.82)
	footer_panel.add_theme_stylebox_override("panel", make_style(Color("28180d"), Color("b88330"), 18, 1))
	add_child(footer_panel)
	style_label(footer_label, 15, Color("fff1c7"))
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer_label.position = Vector2(12.0, 2.0)
	footer_label.size = Vector2(956.0, 34.0)
	footer_label.text = "一二：S 放钩 · W 炸药     布布：↓ 放钩 · ↑ 炸药     Esc 暂停 · 巨型黄金需双人牵引"
	footer_panel.add_child(footer_label)

	depth_meter = DepthMeterScript.new() as Control
	depth_meter.position = Vector2(1788.0, 315.0)
	depth_meter.size = Vector2(112.0, 610.0)
	add_child(depth_meter)

	overlay.position = Vector2(500.0, 245.0)
	overlay.size = Vector2(920.0, 555.0)
	overlay.add_theme_stylebox_override("panel", make_style(Color("5a3517"), Color("ffe18a"), 28, 4))
	add_child(overlay)
	style_label(overlay_title, 48, Color("fff1b3"))
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_title.position = Vector2(42.0, 55.0)
	overlay_title.size = Vector2(836.0, 72.0)
	overlay.add_child(overlay_title)
	style_label(overlay_body, 23, Color("fff6d9"))
	overlay_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_body.position = Vector2(78.0, 158.0)
	overlay_body.size = Vector2(764.0, 170.0)
	overlay.add_child(overlay_body)
	style_label(overlay_hint, 25, Color("ffe16d"))
	overlay_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_hint.position = Vector2(64.0, 502.0)
	overlay_hint.size = Vector2(792.0, 42.0)
	overlay.add_child(overlay_hint)

	build_main_actions()

	build_merchant_shop()
	build_settings_panel()
	level_celebration = LevelCelebrationScript.new() as Control
	level_celebration.position = Vector2.ZERO
	level_celebration.size = Vector2(1920.0, 1080.0)
	level_celebration.connect("finished", Callable(self, "_on_level_celebration_finished"))
	add_child(level_celebration)

func build_main_actions() -> void:
	difficulty_actions.position = Vector2(72.0, 326.0)
	difficulty_actions.size = Vector2(776.0, 84.0)
	overlay.add_child(difficulty_actions)
	var difficulty_title: Label = Label.new()
	style_label(difficulty_title, 19, Color("ffe8a0"))
	difficulty_title.position = Vector2(0.0, 8.0)
	difficulty_title.size = Vector2(88.0, 38.0)
	difficulty_title.text = "难度"
	difficulty_actions.add_child(difficulty_title)
	var difficulty_ids: Array[String] = ["easy", "normal", "hard", "extreme"]
	for difficulty_index: int in range(difficulty_ids.size()):
		var difficulty_id: String = difficulty_ids[difficulty_index]
		var button: Button = Button.new()
		button.position = Vector2(88.0 + float(difficulty_index) * 171.0, 0.0)
		button.size = Vector2(158.0, 48.0)
		button.text = GoldMinerDifficultyScript.display_name(difficulty_id)
		button.add_theme_font_size_override("font_size", 21)
		button.add_theme_color_override("font_color", Color("fff5d1"))
		button.pressed.connect(_on_difficulty_pressed.bind(difficulty_id))
		difficulty_actions.add_child(button)
		difficulty_buttons[difficulty_id] = button
	style_label(difficulty_description_label, 16, Color("f4d88f"))
	difficulty_description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	difficulty_description_label.position = Vector2(80.0, 51.0)
	difficulty_description_label.size = Vector2(696.0, 29.0)
	difficulty_actions.add_child(difficulty_description_label)
	difficulty_actions.visible = false

	menu_actions.position = Vector2(72.0, 414.0)
	menu_actions.size = Vector2(776.0, 78.0)
	overlay.add_child(menu_actions)
	start_button.position = Vector2(0.0, 0.0)
	start_button.size = Vector2(375.0, 72.0)
	start_button.text = "开始游戏"
	start_button.add_theme_font_size_override("font_size", 27)
	start_button.add_theme_color_override("font_color", Color("fff8d7"))
	start_button.add_theme_stylebox_override("normal", make_style(Color("34904c"), Color("d9f28b"), 16, 3))
	start_button.add_theme_stylebox_override("hover", make_style(Color("50b961"), Color("ffffbb"), 16, 3))
	start_button.add_theme_stylebox_override("pressed", make_style(Color("1d6c37"), Color("a8d86a"), 16, 3))
	start_button.pressed.connect(_on_start_pressed)
	menu_actions.add_child(start_button)
	duo_button.position = Vector2(266.0, 0.0)
	duo_button.size = Vector2(244.0, 72.0)
	duo_button.text = "两台设备"
	duo_button.add_theme_font_size_override("font_size", 27)
	duo_button.add_theme_color_override("font_color", Color("fff1c7"))
	duo_button.add_theme_stylebox_override("normal", make_style(Color("87552d"), Color("e6b660"), 16, 3))
	duo_button.add_theme_stylebox_override("hover", make_style(Color("a96e38"), Color("fff0a1"), 16, 3))
	duo_button.add_theme_stylebox_override("pressed", make_style(Color("67401f"), Color("c68a42"), 16, 3))
	duo_button.pressed.connect(func() -> void: duo_requested.emit())
	duo_button.visible = false
	menu_actions.add_child(duo_button)
	settings_button.position = Vector2(401.0, 0.0)
	settings_button.size = Vector2(375.0, 72.0)
	settings_button.text = "游戏设置"
	settings_button.add_theme_font_size_override("font_size", 27)
	settings_button.add_theme_color_override("font_color", Color("fff1c7"))
	settings_button.add_theme_stylebox_override("normal", make_style(Color("87552d"), Color("e6b660"), 16, 3))
	settings_button.add_theme_stylebox_override("hover", make_style(Color("a96e38"), Color("fff0a1"), 16, 3))
	settings_button.add_theme_stylebox_override("pressed", make_style(Color("67401f"), Color("c68a42"), 16, 3))
	settings_button.pressed.connect(_on_settings_pressed)
	menu_actions.add_child(settings_button)
	menu_actions.visible = false

func build_merchant_shop() -> void:
	# This sits above gameplay instead of changing scenes, so the controller can
	# safely keep the same level/session state while players browse supplies.
	shop_backdrop.position = Vector2.ZERO
	shop_backdrop.size = Vector2(1920.0, 1080.0)
	# Keep the gameplay HUD from showing through: cumulative score behind the
	# merchant was easy to mistake for the spendable wallet.
	shop_backdrop.color = Color(0.04, 0.02, 0.01, 0.94)
	shop_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shop_backdrop)
	shop_backdrop.visible = false

	shop_panel.position = Vector2(175.0, 155.0)
	shop_panel.size = Vector2(1570.0, 760.0)
	shop_panel.add_theme_stylebox_override("panel", make_style(Color("633a1e"), Color("ffd66a"), 22, 5))
	shop_backdrop.add_child(shop_panel)
	var inner_wall: Panel = Panel.new()
	inner_wall.position = Vector2(18.0, 18.0)
	inner_wall.size = Vector2(1534.0, 724.0)
	inner_wall.add_theme_stylebox_override("panel", make_style(Color("7a4928"), Color("b87939"), 14, 2))
	inner_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_panel.add_child(inner_wall)
	for plank_index in range(6):
		var plank: ColorRect = ColorRect.new()
		plank.color = Color(0.28, 0.13, 0.055, 0.15)
		plank.position = Vector2(30.0 + float(plank_index) * 250.0, 28.0)
		plank.size = Vector2(4.0, 704.0)
		plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shop_panel.add_child(plank)

	var title: Label = Label.new()
	style_label(title, 46, Color("ffe9a0"))
	title.position = Vector2(56.0, 42.0)
	title.size = Vector2(720.0, 62.0)
	title.text = "矿洞补给站"
	shop_panel.add_child(title)
	style_label(shop_wallet_label, 30, Color("7df19c"))
	shop_wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shop_wallet_label.position = Vector2(690.0, 49.0)
	shop_wallet_label.size = Vector2(420.0, 52.0)
	shop_panel.add_child(shop_wallet_label)

	var speech: Panel = Panel.new()
	speech.position = Vector2(55.0, 124.0)
	speech.size = Vector2(960.0, 156.0)
	speech.add_theme_stylebox_override("panel", make_style(Color("fff5d6"), Color("472811"), 18, 4))
	shop_panel.add_child(speech)
	style_label(shop_speech_label, 26, Color("4d2d17"))
	shop_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shop_speech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shop_speech_label.position = Vector2(33.0, 24.0)
	shop_speech_label.size = Vector2(894.0, 108.0)
	speech.add_child(shop_speech_label)

	style_label(shop_summary_label, 20, Color("ffe7a2"))
	shop_summary_label.position = Vector2(58.0, 296.0)
	shop_summary_label.size = Vector2(910.0, 34.0)
	shop_panel.add_child(shop_summary_label)

	var merchant_glow: Panel = Panel.new()
	merchant_glow.position = Vector2(1102.0, 78.0)
	merchant_glow.size = Vector2(390.0, 390.0)
	merchant_glow.add_theme_stylebox_override("panel", make_style(Color(1.0, 0.75, 0.22, 0.14), Color("f2b94c"), 195, 2))
	merchant_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_panel.add_child(merchant_glow)
	add_icon(shop_panel, MERCHANT_ICON, Vector2(1094.0, 64.0), Vector2(412.0, 412.0))
	var merchant_name: Label = Label.new()
	style_label(merchant_name, 24, Color("fff0b2"))
	merchant_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	merchant_name.position = Vector2(1082.0, 478.0)
	merchant_name.size = Vector2(430.0, 38.0)
	merchant_name.text = "月光矿洞商人 · 鼹鼠阿福"
	shop_panel.add_child(merchant_name)

	for choice in range(1, MineShopCatalogScript.CHOICE_COUNT + 1):
		var card: Button = Button.new()
		card.position = Vector2(55.0 + float(choice - 1) * 345.0, 356.0)
		card.size = Vector2(318.0, 206.0)
		card.focus_mode = Control.FOCUS_ALL
		card.add_theme_font_size_override("font_size", 21)
		card.add_theme_color_override("font_color", Color("4d2d17"))
		card.add_theme_color_override("font_hover_color", Color("38200e"))
		card.add_theme_stylebox_override("normal", make_style(Color("f8d87b"), Color("7a421f"), 16, 4))
		card.add_theme_stylebox_override("hover", make_style(Color("fff0ad"), Color("fff3b0"), 16, 4))
		card.add_theme_stylebox_override("pressed", make_style(Color("d49b39"), Color("583019"), 16, 4))
		card.add_theme_stylebox_override("disabled", make_style(Color("998567"), Color("6a563d"), 16, 3))
		card.pressed.connect(_on_shop_card_pressed.bind(choice))
		shop_panel.add_child(card)
		shop_buttons.append(card)

	style_label(shop_hint_label, 19, Color("f7d47a"))
	shop_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_hint_label.position = Vector2(50.0, 590.0)
	shop_hint_label.size = Vector2(1000.0, 35.0)
	shop_panel.add_child(shop_hint_label)

	shop_continue_button.position = Vector2(1090.0, 565.0)
	shop_continue_button.size = Vector2(380.0, 95.0)
	shop_continue_button.text = "进入下一关  →"
	shop_continue_button.add_theme_font_size_override("font_size", 30)
	shop_continue_button.add_theme_color_override("font_color", Color("fff8d7"))
	shop_continue_button.add_theme_stylebox_override("normal", make_style(Color("34904c"), Color("d9f28b"), 18, 4))
	shop_continue_button.add_theme_stylebox_override("hover", make_style(Color("50b961"), Color("ffffbb"), 18, 4))
	shop_continue_button.add_theme_stylebox_override("pressed", make_style(Color("1d6c37"), Color("a8d86a"), 18, 4))
	shop_continue_button.pressed.connect(_on_shop_continue_pressed)
	shop_panel.add_child(shop_continue_button)

func build_settings_panel() -> void:
	settings_backdrop.position = Vector2.ZERO
	settings_backdrop.size = Vector2(1920.0, 1080.0)
	settings_backdrop.color = Color(0.025, 0.045, 0.065, 0.90)
	settings_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(settings_backdrop)
	settings_backdrop.visible = false

	settings_panel.position = Vector2(285.0, 95.0)
	settings_panel.size = Vector2(1350.0, 890.0)
	settings_panel.add_theme_stylebox_override("panel", make_style(Color("173044"), Color("6dd4df"), 24, 4))
	settings_backdrop.add_child(settings_panel)
	var title: Label = Label.new()
	style_label(title, 44, Color("e8fbff"))
	title.position = Vector2(60.0, 38.0)
	title.size = Vector2(680.0, 60.0)
	title.text = "开局参数设置"
	settings_panel.add_child(title)
	var description: Label = Label.new()
	style_label(description, 19, Color("b9dce4"))
	description.position = Vector2(62.0, 103.0)
	description.size = Vector2(1210.0, 52.0)
	description.text = "这些参数会保存到本机，下次启动仍然有效。建议先从默认值开始，每次只调整一两项。"
	settings_panel.add_child(description)

	add_number_setting("swing_speed", "钩子左右摆动速度（越小越慢）", Vector2(65.0, 175.0), 0.30, 1.10, 0.05, " rad/s")
	add_number_setting("shoot_speed", "出钩速度", Vector2(65.0, 310.0), 300.0, 900.0, 20.0, " px/s")
	add_number_setting("empty_retract_speed", "空钩回收速度（失败后快速重试）", Vector2(65.0, 445.0), 500.0, 1100.0, 20.0, " px/s")
	add_number_setting("windup_duration", "出钩蓄力时间", Vector2(65.0, 580.0), 0.08, 0.35, 0.01, " 秒")
	add_number_setting("item_pull_multiplier", "物品拉取速度倍率", Vector2(700.0, 175.0), 0.65, 1.60, 0.05, " ×")
	add_number_setting("level_time_multiplier", "关卡时间倍率", Vector2(700.0, 310.0), 0.70, 1.60, 0.05, " ×")
	add_number_setting("goal_multiplier", "目标金额倍率（越低越容易）", Vector2(700.0, 445.0), 0.65, 1.50, 0.05, " ×")
	add_number_setting("initial_dynamite", "每位玩家初始炸药", Vector2(700.0, 580.0), 0.0, 6.0, 1.0, " 根")
	add_number_setting("sound_volume", "音效音量", Vector2(700.0, 690.0), 0.0, 1.0, 0.05, " ×")

	var fullscreen_label: Label = Label.new()
	style_label(fullscreen_label, 21, Color("e0f5f7"))
	fullscreen_label.position = Vector2(66.0, 710.0)
	fullscreen_label.size = Vector2(280.0, 40.0)
	fullscreen_label.text = "显示模式"
	settings_panel.add_child(fullscreen_label)
	var fullscreen_toggle: CheckButton = CheckButton.new()
	fullscreen_toggle.position = Vector2(330.0, 700.0)
	fullscreen_toggle.size = Vector2(250.0, 55.0)
	fullscreen_toggle.text = "4K 全屏"
	fullscreen_toggle.add_theme_font_size_override("font_size", 22)
	settings_panel.add_child(fullscreen_toggle)
	setting_controls["fullscreen"] = fullscreen_toggle

	settings_reset_button.position = Vector2(62.0, 790.0)
	settings_reset_button.size = Vector2(270.0, 65.0)
	settings_reset_button.text = "恢复默认"
	settings_reset_button.add_theme_font_size_override("font_size", 23)
	settings_reset_button.add_theme_stylebox_override("normal", make_style(Color("596b78"), Color("a7bdc8"), 14, 2))
	settings_reset_button.add_theme_stylebox_override("hover", make_style(Color("728794"), Color("d6edf4"), 14, 2))
	settings_reset_button.pressed.connect(_on_settings_reset_pressed)
	settings_panel.add_child(settings_reset_button)
	settings_cancel_button.position = Vector2(690.0, 790.0)
	settings_cancel_button.size = Vector2(270.0, 65.0)
	settings_cancel_button.text = "取消"
	settings_cancel_button.add_theme_font_size_override("font_size", 23)
	settings_cancel_button.add_theme_stylebox_override("normal", make_style(Color("704238"), Color("d69a7f"), 14, 2))
	settings_cancel_button.add_theme_stylebox_override("hover", make_style(Color("92584a"), Color("ffd1ae"), 14, 2))
	settings_cancel_button.pressed.connect(_on_settings_cancel_pressed)
	settings_panel.add_child(settings_cancel_button)
	settings_apply_button.position = Vector2(980.0, 790.0)
	settings_apply_button.size = Vector2(305.0, 65.0)
	settings_apply_button.text = "保存并返回"
	settings_apply_button.add_theme_font_size_override("font_size", 23)
	settings_apply_button.add_theme_color_override("font_color", Color("f7fff2"))
	settings_apply_button.add_theme_stylebox_override("normal", make_style(Color("318657"), Color("aeea8c"), 14, 3))
	settings_apply_button.add_theme_stylebox_override("hover", make_style(Color("47a96b"), Color("e5ffb1"), 14, 3))
	settings_apply_button.pressed.connect(_on_settings_apply_pressed)
	settings_panel.add_child(settings_apply_button)

func add_number_setting(key: String, title: String, setting_position: Vector2, minimum: float, maximum: float, step: float, suffix: String) -> void:
	var label: Label = Label.new()
	style_label(label, 20, Color("e0f5f7"))
	label.position = setting_position
	label.size = Vector2(555.0, 34.0)
	label.text = title
	settings_panel.add_child(label)
	var spin_box: SpinBox = SpinBox.new()
	spin_box.position = setting_position + Vector2(0.0, 42.0)
	spin_box.size = Vector2(555.0, 52.0)
	spin_box.min_value = minimum
	spin_box.max_value = maximum
	spin_box.step = step
	spin_box.allow_greater = false
	spin_box.allow_lesser = false
	spin_box.suffix = suffix
	spin_box.add_theme_font_size_override("font_size", 21)
	settings_panel.add_child(spin_box)
	setting_controls[key] = spin_box

func update_status(level_name: String, level_number: int, total_money: int, _level_money: int, goal: int, seconds_left: int, p1_dynamite: int, p2_dynamite: int, p1_money: int = 0, p2_money: int = 0, combo_count: int = 0, combo_time: float = 0.0, is_goal_reached: bool = false, objective_text: String = "", difficulty_name: String = "") -> void:
	money_value.text = "$ %d" % total_money
	goal_value.text = "$ %d / $%d" % [total_money, goal]
	if goal_progress_bar != null:
		goal_progress_bar.call("set_progress", total_money, goal, is_goal_reached)
	var minutes: int = int(seconds_left / 60)
	var seconds: int = seconds_left % 60
	timer_label.text = "时间：%02d:%02d" % [minutes, seconds]
	timer_label.add_theme_color_override("font_color", Color("d34f25") if seconds_left <= 15 else Color("d16624"))
	timer_urgent = seconds_left <= 10
	stage_label.add_theme_font_size_override("font_size", 24)
	stage_label.position = Vector2(1455.0, 83.0)
	stage_label.size = Vector2(430.0, 64.0)
	var difficulty_suffix: String = " · " + difficulty_name if not difficulty_name.is_empty() else ""
	stage_label.text = "第 %d 关 · %s%s" % [level_number, level_name, difficulty_suffix]
	objective_label.text = objective_text
	objective_panel.visible = not objective_text.is_empty()
	p1_label.text = "一二\n$ %d" % p1_money
	p2_label.text = "布布\n$ %d" % p2_money
	if p1_dynamite_counter != null:
		p1_dynamite_counter.call("set_count", p1_dynamite)
	if p2_dynamite_counter != null:
		p2_dynamite_counter.call("set_count", p2_dynamite)
	set_combo(combo_count, combo_time)

func pulse_money(_amount: int) -> void:
	money_pulse_time = 0.34
	money_value.pivot_offset = Vector2(0.0, money_value.size.y * 0.5)

func set_combo(combo_count: int, combo_time: float) -> void:
	combo_panel.visible = combo_count >= 2 and combo_time > 0.0
	combo_label.text = "双人连携  ×%d" % combo_count
	combo_meter.value = combo_time

func show_event_banner(title: String, body: String, _duration: float) -> void:
	toast_panel.visible = false
	event_title.text = title
	event_body.text = body
	# The gameplay modifier can last much longer than its announcement. The
	# compact chip disappears quickly so aiming is never obscured.
	event_total_time = 1.25
	event_time = event_total_time
	event_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	event_panel.scale = Vector2.ONE * 0.86
	event_panel.visible = true

## Two-device play only exists on the web page.
func set_duo_available(is_available: bool) -> void:
	duo_button.visible = is_available
	start_button.size.x = 244.0 if is_available else 375.0
	settings_button.position.x = 532.0 if is_available else 401.0
	settings_button.size.x = 244.0 if is_available else 375.0

func hide_touch_dynamite(player_index: int) -> void:
	if player_index >= 0 and player_index < touch_dynamite_buttons.size():
		touch_dynamite_buttons[player_index].visible = false

func hide_event_banner() -> void:
	event_time = 0.0
	event_panel.visible = false

func show_toast(message: String) -> void:
	if not message.is_empty():
		hide_event_banner()
	toast_label.text = message
	toast_panel.visible = not message.is_empty()

func show_overlay(title: String, body: String, hint: String) -> void:
	hide_level_celebration()
	hide_shop()
	hide_settings()
	hide_event_banner()
	set_combo(0, 0.0)
	menu_actions.visible = false
	difficulty_actions.visible = false
	overlay_action_row.visible = false
	objective_panel.visible = false
	if depth_meter != null:
		depth_meter.visible = false
	overlay.visible = true
	overlay_title.text = title
	overlay_body.text = body
	overlay_hint.text = hint

func hide_overlay() -> void:
	overlay.visible = false
	menu_actions.visible = false
	overlay_action_row.visible = false
	difficulty_actions.visible = false
	if depth_meter != null:
		depth_meter.visible = true

func show_main_actions(selected_difficulty: String = "easy") -> void:
	menu_actions.visible = true
	difficulty_actions.visible = true
	set_difficulty_selection(selected_difficulty)

func set_difficulty_selection(selected_difficulty: String) -> void:
	var normalized_id: String = GoldMinerDifficultyScript.normalize(selected_difficulty)
	for difficulty_key in difficulty_buttons:
		var button: Button = difficulty_buttons[difficulty_key] as Button
		if button == null:
			continue
		var is_selected: bool = String(difficulty_key) == normalized_id
		button.add_theme_stylebox_override("normal", make_style(Color("397f4a") if is_selected else Color("74482a"), Color("fff0a0") if is_selected else Color("c89650"), 12, 3 if is_selected else 2))
		button.add_theme_stylebox_override("hover", make_style(Color("50a961") if is_selected else Color("956039"), Color("ffffbd"), 12, 3))
	difficulty_description_label.text = GoldMinerDifficultyScript.description(normalized_id)

func play_dynamite_used(player_index: int) -> void:
	var counter: Control = p1_dynamite_counter if player_index == 0 else p2_dynamite_counter
	if counter != null:
		counter.call("play_use")

func play_goal_reached() -> void:
	if goal_progress_bar != null:
		goal_progress_bar.call("play_reached")

func show_shop(wallet: int, total_income: int, level_income: int, level_goal: int, _seconds_left: int) -> void:
	hide_level_celebration()
	hide_overlay()
	hide_settings()
	objective_panel.visible = false
	if depth_meter != null:
		depth_meter.visible = false
	shop_backdrop.visible = true
	shop_total_income = total_income
	shop_level_income = level_income
	shop_level_goal = maxi(1, level_goal)
	shop_speech_label.text = "干得漂亮，一二和布布！商店只扣“可用金币”；用于通关的累计成绩不会减少。买好后按 Enter 或点击右下角出发。"
	shop_hint_label.text = "点击商品或按 1 / 2 / 3 购买 · 每样补给限购一件 · 不买也可以直接出发"
	refresh_shop(wallet, {})

func refresh_shop(wallet: int, purchased: Dictionary) -> void:
	var spent_total: int = maxi(0, shop_total_income - wallet)
	shop_wallet_label.text = "可用金币  $%d" % wallet
	shop_summary_label.text = "本关新收入 $%d  ·  累计成绩 $%d / $%d（不会扣） ·  已购物 -$%d" % [shop_level_income, shop_total_income, shop_level_goal, spent_total]
	for button_index in range(shop_buttons.size()):
		var choice: int = button_index + 1
		var is_bought: bool = bool(purchased.get(choice, false))
		shop_buttons[button_index].disabled = is_bought
		shop_buttons[button_index].text = MineShopCatalogScript.card_text(choice, is_bought)

func show_shop_message(message: String) -> void:
	shop_speech_label.text = message

func hide_shop() -> void:
	shop_backdrop.visible = false

func show_level_celebration(level_number: int, level_income: int, level_goal: int, total_income: int, starting_income: int) -> void:
	hide_shop()
	hide_overlay()
	hide_settings()
	hide_event_banner()
	set_combo(0, 0.0)
	objective_panel.visible = false
	if depth_meter != null:
		depth_meter.visible = false
	if level_celebration != null:
		level_celebration.call("show_result", level_number, level_income, level_goal, total_income, starting_income)

func hide_level_celebration() -> void:
	if level_celebration != null:
		level_celebration.call("hide_result")

func _on_level_celebration_finished() -> void:
	level_celebration_finished.emit()

func show_settings(values: Dictionary, default_values: Dictionary) -> void:
	hide_level_celebration()
	hide_overlay()
	hide_shop()
	setting_default_values = default_values.duplicate(true)
	apply_values_to_setting_controls(values)
	settings_backdrop.visible = true

func hide_settings() -> void:
	settings_backdrop.visible = false

func apply_values_to_setting_controls(values: Dictionary) -> void:
	set_spin_value("swing_speed", float(values.get("swing_speed", 0.66)))
	set_spin_value("shoot_speed", float(values.get("shoot_speed", 560.0)))
	set_spin_value("empty_retract_speed", float(values.get("empty_retract_speed", 820.0)))
	set_spin_value("windup_duration", float(values.get("windup_duration", 0.18)))
	set_spin_value("item_pull_multiplier", float(values.get("item_pull_multiplier", 1.0)))
	set_spin_value("level_time_multiplier", float(values.get("level_time_multiplier", 1.0)))
	set_spin_value("goal_multiplier", float(values.get("goal_multiplier", 1.0)))
	set_spin_value("initial_dynamite", float(values.get("initial_dynamite", 2)))
	set_spin_value("sound_volume", float(values.get("sound_volume", 0.85)))
	var fullscreen_toggle: CheckButton = setting_controls.get("fullscreen") as CheckButton
	if fullscreen_toggle != null:
		fullscreen_toggle.button_pressed = bool(values.get("fullscreen", true))

func set_spin_value(key: String, value: float) -> void:
	var spin_box: SpinBox = setting_controls.get(key) as SpinBox
	if spin_box != null:
		spin_box.value = value

func collect_setting_values() -> Dictionary:
	var fullscreen_toggle: CheckButton = setting_controls.get("fullscreen") as CheckButton
	return {
		"swing_speed": spin_value("swing_speed"),
		"shoot_speed": spin_value("shoot_speed"),
		"empty_retract_speed": spin_value("empty_retract_speed"),
		"windup_duration": spin_value("windup_duration"),
		"item_pull_multiplier": spin_value("item_pull_multiplier"),
		"level_time_multiplier": spin_value("level_time_multiplier"),
		"goal_multiplier": spin_value("goal_multiplier"),
		"initial_dynamite": int(round(spin_value("initial_dynamite"))),
		"sound_volume": spin_value("sound_volume"),
		"fullscreen": fullscreen_toggle.button_pressed if fullscreen_toggle != null else true,
	}

func spin_value(key: String) -> float:
	var spin_box: SpinBox = setting_controls.get(key) as SpinBox
	return spin_box.value if spin_box != null else 0.0

func _on_shop_card_pressed(choice: int) -> void:
	shop_choice_selected.emit(choice)

func _on_shop_continue_pressed() -> void:
	shop_continue_requested.emit()

func _on_start_pressed() -> void:
	start_requested.emit()

func _on_settings_pressed() -> void:
	settings_requested.emit()

func _on_settings_apply_pressed() -> void:
	settings_applied.emit(collect_setting_values())

func _on_settings_cancel_pressed() -> void:
	settings_cancelled.emit()

func _on_settings_reset_pressed() -> void:
	apply_values_to_setting_controls(setting_default_values)

func _on_exit_pressed() -> void:
	exit_requested.emit()

func _on_difficulty_pressed(difficulty_id: String) -> void:
	difficulty_selected.emit(difficulty_id)

# --- Pause, retry and touch controls -------------------------------------

func build_extras() -> void:
	# The pause button sits in the free top-right corner of the header.
	pause_button.position = Vector2(1786.0, 34.0)
	pause_button.size = Vector2(112.0, 52.0)
	pause_button.text = "暂停"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.add_theme_color_override("font_color", Color("6a461c"))
	pause_button.add_theme_stylebox_override("normal", make_style(Color("ffd85a"), Color("cf9a27"), 18, 3))
	pause_button.add_theme_stylebox_override("hover", make_style(Color("ffe888"), Color("8c5e13"), 18, 3))
	pause_button.add_theme_stylebox_override("pressed", make_style(Color("e1ad34"), Color("754915"), 18, 3))
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	exit_button.get_parent().add_child(pause_button)
	exit_button.focus_mode = Control.FOCUS_NONE

	overlay_action_row.position = Vector2(72.0, 414.0)
	overlay_action_row.size = Vector2(776.0, 78.0)
	overlay_action_row.visible = false
	overlay.add_child(overlay_action_row)

	var touch_specs: Array = [
		[0, "一二\n炸药", Vector2(24.0, 940.0), Color(0.12, 0.30, 0.34, 0.78), Color("73dae6")],
		[1, "布布\n炸药", Vector2(1676.0, 940.0), Color(0.32, 0.20, 0.22, 0.78), Color("e6a06d")],
	]
	for spec: Array in touch_specs:
		var button: Button = Button.new()
		button.position = spec[2]
		button.size = Vector2(220.0, 116.0)
		button.text = spec[1]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 26)
		button.add_theme_color_override("font_color", Color("fff6d9"))
		button.add_theme_stylebox_override("normal", make_style(spec[3], spec[4], 24, 3))
		button.add_theme_stylebox_override("hover", make_style(spec[3], spec[4], 24, 3))
		button.add_theme_stylebox_override("pressed", make_style(spec[3].lightened(0.25), spec[4], 24, 3))
		button.pressed.connect(touch_dynamite_pressed.emit.bind(int(spec[0])))
		button.visible = false
		add_child(button)
		touch_dynamite_buttons.append(button)

func show_overlay_actions(actions: Array) -> void:
	# actions: [[action_id, label], ...] laid out as one row of equal buttons.
	for child: Node in overlay_action_row.get_children():
		child.queue_free()
	var count: int = maxi(1, actions.size())
	var gap: float = 22.0
	var width: float = (overlay_action_row.size.x - gap * float(count - 1)) / float(count)
	for action_index: int in range(actions.size()):
		var action: Array = actions[action_index]
		var button: Button = Button.new()
		button.position = Vector2(float(action_index) * (width + gap), 0.0)
		button.size = Vector2(width, 72.0)
		button.text = String(action[1])
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 26)
		button.add_theme_color_override("font_color", Color("fff8d7"))
		var is_primary: bool = action_index == 0
		button.add_theme_stylebox_override("normal", make_style(Color("34904c") if is_primary else Color("87552d"), Color("d9f28b") if is_primary else Color("e6b660"), 16, 3))
		button.add_theme_stylebox_override("hover", make_style(Color("50b961") if is_primary else Color("a96e38"), Color("ffffbb"), 16, 3))
		button.add_theme_stylebox_override("pressed", make_style(Color("1d6c37") if is_primary else Color("67401f"), Color("a8d86a"), 16, 3))
		button.pressed.connect(overlay_action_pressed.emit.bind(String(action[0])))
		overlay_action_row.add_child(button)
	overlay_action_row.visible = true

func set_play_controls_visible(is_playing: bool, show_touch: bool) -> void:
	pause_button.visible = is_playing
	for button: Button in touch_dynamite_buttons:
		button.visible = is_playing and show_touch

func is_point_on_touch_control(point: Vector2) -> bool:
	var controls: Array[Control] = [exit_button, pause_button]
	for button: Button in touch_dynamite_buttons:
		controls.append(button)
	for control: Control in controls:
		if control.is_visible_in_tree() and control.get_global_rect().has_point(point):
			return true
	return false
