class_name MineItem
extends Node2D
## A mine target with game data and a texture-driven visual.  The controller
## owns score/timers; this node only owns movement, attachment, and rendering.

const GOLD_CLUSTER: Texture2D = preload("res://assets/items/gold_cluster.png")
const DIAMOND: Texture2D = preload("res://assets/items/diamond.png")
const ROCK: Texture2D = preload("res://assets/items/rock.png")
const TREASURE_PIG: Texture2D = preload("res://assets/items/treasure_pig.png")
const MINE_MERCHANT: Texture2D = preload("res://assets/items/mine_merchant.png")

var kind: String = "gold_small"
## Same number for the same item on both devices.
var net_id: int = -1
var value: int = 0
var weight: float = 1.0
var requires_team_lift: bool = false
var home_position: Vector2 = Vector2.ZERO
var hook_owners: Array[MiningHook] = []
var radius: float = 28.0
var idle_time: float = 0.0
var item_sprite: Sprite2D
var accessory_sprite: Sprite2D
var visual_scale: float = 0.055
var catch_reaction_time: float = 0.0
var pull_intensity: float = 0.0
var event_active: bool = false
var event_phase: float = 0.0
var motion_kind: String = "static"
var motion_amplitude: float = 0.0
var motion_speed: float = 0.0

func _ready() -> void:
	item_sprite = Sprite2D.new()
	item_sprite.name = "ItemArt"
	item_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	item_sprite.z_index = 1
	add_child(item_sprite)
	accessory_sprite = Sprite2D.new()
	accessory_sprite.name = "ItemAccessory"
	accessory_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	accessory_sprite.z_index = 2
	add_child(accessory_sprite)
	refresh_art()

func configure(spec: MineSpawnSpec) -> void:
	kind = spec.kind
	position = spec.world_position
	home_position = spec.world_position
	value = spec.value
	weight = spec.weight
	requires_team_lift = spec.team_lift
	motion_kind = spec.motion_kind
	motion_amplitude = spec.motion_amplitude
	motion_speed = spec.motion_speed
	if kind == "mole" and motion_kind == "static":
		motion_kind = "sway_x"
		motion_amplitude = 92.0
		motion_speed = 1.9
	elif kind == "diamond_pig" and motion_kind == "static":
		motion_kind = "sway_x"
		motion_amplitude = 108.0
		motion_speed = 2.1
	radius = radius_for_kind()
	refresh_art()
	queue_redraw()

func _process(delta: float) -> void:
	idle_time += delta
	catch_reaction_time = maxf(0.0, catch_reaction_time - delta)
	event_phase += delta
	if hook_owners.is_empty():
		update_idle_motion()
	if item_sprite != null:
		var hover_amount: float = 2.0
		if kind == "bag":
			hover_amount = 5.5
		elif kind == "rock":
			hover_amount = 0.35
		elif kind == "hazard_bomb":
			hover_amount = 1.0
		var hover: float = sin(idle_time * 2.2 + home_position.x * 0.012) * hover_amount
		item_sprite.position = Vector2(0.0, -radius * 0.16 + hover)
		var personality_pulse: float = 0.018
		if kind == "gem":
			personality_pulse = 0.045
		elif kind == "rock":
			personality_pulse = 0.004
		var pulse: float = 1.0 + sin(idle_time * 3.1) * personality_pulse
		var catch_squash: float = 0.0
		if catch_reaction_time > 0.0:
			var catch_progress: float = 1.0 - catch_reaction_time / 0.11
			var reaction_strength: float = 0.14
			if kind == "gem":
				reaction_strength = 0.20
			elif kind == "rock":
				reaction_strength = 0.045
			elif kind == "mole" or kind == "diamond_pig" or kind == "bag":
				reaction_strength = 0.17
			catch_squash = sin(catch_progress * PI) * reaction_strength
		var pull_tug: float = sin(idle_time * 10.0) * pull_intensity * 0.035
		item_sprite.scale = Vector2(visual_scale * pulse * (1.0 + catch_squash + pull_tug), visual_scale * pulse * (1.0 - catch_squash * 0.55 - pull_tug * 0.45))
		if kind == "gem":
			item_sprite.rotation = sin(idle_time * 2.8) * 0.09 + pull_tug
		elif kind == "mole" or kind == "diamond_pig":
			item_sprite.rotation = sin(idle_time * 5.5) * 0.055
		elif kind == "bag":
			item_sprite.rotation = sin(idle_time * 3.4) * 0.035
		else:
			item_sprite.rotation = pull_tug * 0.35
		var flash_strength: float = 0.0
		if catch_reaction_time > 0.0:
			flash_strength = catch_reaction_time / 0.11
		elif event_active:
			flash_strength = maxf(0.0, sin(event_phase * 6.0)) * 0.28
		item_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color("fff3b0"), flash_strength)
		if accessory_sprite != null and accessory_sprite.texture != null:
			var accessory_pulse: float = 1.0 + (sin(idle_time * 6.8) * 0.5 + 0.5) * 0.10
			accessory_sprite.position = Vector2(radius * 0.66, -radius * 0.22 + hover)
			accessory_sprite.rotation = sin(idle_time * 4.6) * 0.12
			accessory_sprite.scale = Vector2.ONE * (radius / 1400.0) * accessory_pulse
	queue_redraw()

func update_idle_motion() -> void:
	var phase: float = idle_time * motion_speed + home_position.y * 0.01
	match motion_kind:
		"sway_x":
			position = home_position + Vector2(sin(phase) * motion_amplitude, 0.0)
		"sway_y":
			position = home_position + Vector2(0.0, sin(phase) * motion_amplitude)
		"orbit":
			position = home_position + Vector2(cos(phase) * motion_amplitude, sin(phase) * motion_amplitude * 0.55)
		_:
			position = home_position

func is_moving_target() -> bool:
	return motion_kind != "static" and not is_hazard()

func is_hazard() -> bool:
	return kind == "hazard_bomb"

func can_attach(hook: MiningHook) -> bool:
	if is_hazard():
		return false
	return hook_owners.is_empty() or (requires_team_lift and hook_owners.size() == 1 and hook_owners[0] != hook)

func attach_hook(hook: MiningHook) -> bool:
	if not can_attach(hook):
		return false
	hook_owners.append(hook)
	play_catch_reaction()
	queue_redraw()
	return true

func detach_all_hooks() -> void:
	hook_owners.clear()
	pull_intensity = 0.0
	queue_redraw()

func play_catch_reaction() -> void:
	catch_reaction_time = 0.11

func is_catch_locked() -> bool:
	return catch_reaction_time > 0.035

func set_pull_feedback(speed: float) -> void:
	pull_intensity = clampf(1.0 - speed / 760.0, 0.05, 1.0)

func set_event_active(is_active: bool) -> void:
	event_active = is_active
	if is_active:
		event_phase = 0.0

func radius_for_kind() -> float:
	match kind:
		"gold_small": return 27.0
		"gold_medium": return 39.0
		"gold_large": return 54.0
		"giant_gold": return 78.0
		"gem": return 20.0
		"rock": return 46.0
		"bag": return 33.0
		"mole": return 32.0
		"diamond_pig": return 36.0
		"hazard_bomb": return 34.0
		_: return 28.0

func refresh_art() -> void:
	if item_sprite == null:
		return
	if accessory_sprite != null:
		accessory_sprite.texture = null
	match kind:
		"gem":
			item_sprite.texture = DIAMOND
			visual_scale = radius / 420.0
		"rock":
			item_sprite.texture = ROCK
			visual_scale = radius / 610.0
		"bag":
			item_sprite.texture = MINE_MERCHANT
			visual_scale = radius / 520.0
		"mole":
			item_sprite.texture = TREASURE_PIG
			visual_scale = radius / 560.0
		"diamond_pig":
			item_sprite.texture = TREASURE_PIG
			visual_scale = radius / 560.0
			if accessory_sprite != null:
				accessory_sprite.texture = DIAMOND
		"hazard_bomb":
			item_sprite.texture = null
			visual_scale = 1.0
		_:
			item_sprite.texture = GOLD_CLUSTER
			visual_scale = radius / 540.0
	item_sprite.scale = Vector2.ONE * visual_scale

func _draw() -> void:
	var hover: float = sin(idle_time * 2.2 + home_position.x * 0.012) * 2.0
	var shadow_alpha: float = 0.22 if hook_owners.is_empty() else 0.16
	var shadow_color: Color = Color(0.035, 0.075, 0.14, shadow_alpha) if kind.begins_with("gold") or kind == "giant_gold" else Color(0.0, 0.0, 0.0, shadow_alpha)
	draw_ellipse(Vector2(9.0, radius * 0.70 + hover * 0.2), radius * 1.05, radius * 0.24, shadow_color)
	if kind == "hazard_bomb":
		draw_hazard_bomb(hover)
		return
	if kind == "gem":
		var gem_glow: float = 0.10 + sin(idle_time * 4.0) * 0.035
		draw_circle(Vector2.ZERO, radius + 18.0, Color(0.15, 0.78, 1.0, gem_glow))
		for sparkle_index: int in range(3):
			var sparkle_angle: float = idle_time * (0.7 + float(sparkle_index) * 0.22) + TAU * float(sparkle_index) / 3.0
			var sparkle_position: Vector2 = Vector2(cos(sparkle_angle), sin(sparkle_angle)) * (radius + 10.0)
			var sparkle_alpha: float = 0.35 + sin(idle_time * 5.0 + float(sparkle_index)) * 0.25
			draw_line(sparkle_position - Vector2(4.0, 0.0), sparkle_position + Vector2(4.0, 0.0), Color(0.8, 0.98, 1.0, sparkle_alpha), 1.5)
			draw_line(sparkle_position - Vector2(0.0, 4.0), sparkle_position + Vector2(0.0, 4.0), Color(0.8, 0.98, 1.0, sparkle_alpha), 1.5)
	elif kind == "gold_medium":
		var medium_glow: float = 0.055 + sin(idle_time * 3.3) * 0.018
		draw_circle(Vector2.ZERO, radius + 11.0, Color(1.0, 0.67, 0.12, medium_glow))
		draw_arc(Vector2.ZERO, radius + 7.0, 0.0, TAU, 32, Color(0.38, 0.66, 0.84, 0.16), 2.0)
	elif kind == "gold_large" or kind == "giant_gold":
		var rare_pulse: float = 0.13 + sin(idle_time * 3.3) * 0.035
		draw_circle(Vector2.ZERO, radius + 19.0, Color(0.16, 0.36, 0.67, rare_pulse * 0.58))
		draw_arc(Vector2.ZERO, radius + 15.0 + sin(idle_time * 2.7) * 2.0, 0.0, TAU, 40, Color(0.56, 0.88, 1.0, rare_pulse * 1.7), 3.0)
		for glint_index: int in range(3):
			var glint_angle: float = idle_time * 0.7 + float(glint_index) * TAU / 3.0
			var glint_position: Vector2 = Vector2(cos(glint_angle), sin(glint_angle)) * (radius + 8.0)
			draw_circle(glint_position, 2.5, Color(1.0, 0.91, 0.47, 0.72))
	elif kind == "gold_small":
		var small_glint: Vector2 = Vector2(-radius * 0.33, -radius * 0.40)
		draw_line(small_glint - Vector2(3.0, 0.0), small_glint + Vector2(3.0, 0.0), Color(1.0, 0.96, 0.62, 0.48), 1.5)
	elif kind == "diamond_pig":
		draw_pig_diamond(hover)
	if kind == "rock" and pull_intensity > 0.45:
		for dust_index: int in range(4):
			var dust_x: float = -radius * 0.6 + float(dust_index) * radius * 0.42
			var dust_y: float = radius * 0.62 + sin(idle_time * 7.0 + float(dust_index)) * 5.0
			draw_circle(Vector2(dust_x, dust_y), 3.5, Color(0.68, 0.64, 0.57, 0.34))
	if event_active:
		var event_alpha: float = 0.48 + sin(event_phase * 6.0) * 0.18
		draw_arc(Vector2.ZERO, radius + 22.0 + sin(event_phase * 4.0) * 3.0, 0.0, TAU, 36, Color(1.0, 0.87, 0.38, event_alpha), 4.0)
	if requires_team_lift:
		var pulse: float = 0.62 + sin(idle_time * 5.0) * 0.18
		draw_arc(Vector2.ZERO, radius + 16.0, 0.0, TAU, 36, Color(0.55, 0.93, 1.0, pulse * 0.32), 8.0)
		draw_arc(Vector2.ZERO, radius + 11.0, 0.0, TAU, 36, Color(0.55, 0.93, 1.0, pulse), 3.0)
		var teamwork_y: float = -radius - 24.0
		draw_circle(Vector2(-10.0, teamwork_y), 7.0, Color(0.55, 0.93, 1.0, pulse))
		draw_circle(Vector2(10.0, teamwork_y), 7.0, Color(1.0, 0.72, 0.48, pulse))
		draw_arc(Vector2(0.0, teamwork_y + 2.0), 14.0, 0.12, PI - 0.12, 18, Color("e4f8ff"), 3.0)

func draw_hazard_bomb(hover: float) -> void:
	var pulse: float = sin(idle_time * 6.5) * 0.5 + 0.5
	var bomb_center: Vector2 = Vector2(0.0, -7.0 + hover * 0.25)
	draw_circle(bomb_center, radius + 12.0 + pulse * 4.0, Color(1.0, 0.22, 0.08, 0.07 + pulse * 0.05))
	draw_arc(bomb_center, radius + 9.0 + pulse * 3.0, 0.0, TAU, 36, Color(1.0, 0.36, 0.12, 0.45 + pulse * 0.30), 3.0)
	draw_circle(bomb_center, radius * 0.76, Color("242635"))
	draw_circle(bomb_center + Vector2(-8.0, -10.0), radius * 0.43, Color("454b63"))
	draw_arc(bomb_center, radius * 0.76, 0.2, PI * 1.55, 28, Color("11131d"), 4.0)
	draw_rect(Rect2(bomb_center + Vector2(-9.0, -radius * 0.92), Vector2(18.0, 10.0)), Color("8b6541"), true)
	var fuse_points: PackedVector2Array = PackedVector2Array([
		bomb_center + Vector2(0.0, -radius * 0.86),
		bomb_center + Vector2(10.0, -radius * 1.12),
		bomb_center + Vector2(20.0, -radius * 1.02),
	])
	draw_polyline(fuse_points, Color("4c3527"), 4.0, true)
	var spark: Vector2 = fuse_points[fuse_points.size() - 1]
	draw_circle(spark, 4.0 + pulse * 3.0, Color(1.0, 0.80, 0.22, 0.85))
	draw_line(spark - Vector2(9.0, 0.0), spark + Vector2(9.0, 0.0), Color(1.0, 0.48, 0.12, pulse), 2.0)
	draw_line(spark - Vector2(0.0, 9.0), spark + Vector2(0.0, 9.0), Color(1.0, 0.48, 0.12, pulse), 2.0)
	draw_circle(bomb_center + Vector2(0.0, 2.0), 10.0, Color("f4b83e"))
	draw_string(ThemeDB.fallback_font, bomb_center + Vector2(-5.0, 8.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color("4a241c"))

func draw_pig_diamond(hover: float) -> void:
	var gem_center: Vector2 = Vector2(radius * 0.66, -radius * 0.12 + hover)
	draw_circle(gem_center, 15.0, Color(0.20, 0.84, 1.0, 0.10))
	var sparkle_alpha: float = 0.45 + (sin(idle_time * 7.0) * 0.5 + 0.5) * 0.45
	var sparkle: Vector2 = gem_center + Vector2(11.0, -10.0)
	draw_line(sparkle - Vector2(4.0, 0.0), sparkle + Vector2(4.0, 0.0), Color(0.86, 1.0, 1.0, sparkle_alpha), 1.5)
	draw_line(sparkle - Vector2(0.0, 4.0), sparkle + Vector2(0.0, 4.0), Color(0.86, 1.0, 1.0, sparkle_alpha), 1.5)
