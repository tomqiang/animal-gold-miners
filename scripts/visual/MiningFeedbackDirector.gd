class_name MiningFeedbackDirector
extends Node2D
## Lightweight, Compatibility-renderer-safe juice. Effects are procedural so
## they scale cleanly to 4K and require no extra particle textures.

var effects: Array[Dictionary] = []
signal dynamite_exploded(world_position: Vector2)

func _ready() -> void:
	z_index = 8
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	for effect_index: int in range(effects.size() - 1, -1, -1):
		var effect: Dictionary = effects[effect_index]
		var age: float = float(effect.get("age", 0.0)) + delta
		effect["age"] = age
		if String(effect.get("type", "")) == "dynamite_throw" and not bool(effect.get("exploded", false)) and age >= float(effect.get("life", 0.88)) * 0.52:
			effect["exploded"] = true
			var explosion_position: Vector2 = effect.get("end", Vector2.ZERO) as Vector2
			dynamite_exploded.emit(explosion_position)
		effects[effect_index] = effect
		if age >= float(effect.get("life", 0.5)):
			effects.remove_at(effect_index)
	queue_redraw()

func play_catch(world_position: Vector2, kind: String) -> void:
	var effect_color: Color = color_for_kind(kind)
	add_effect("burst", world_position, 0.34, effect_color, "", 13)
	add_effect("ring", world_position, 0.26, effect_color, "", 0)

func play_delivery(world_position: Vector2, amount: int, combo_bonus: int) -> void:
	var message: String = "+$%d" % amount
	if combo_bonus > 0:
		message += "  连携 +$%d" % combo_bonus
	add_effect("score", world_position, 1.25, Color("ffe16d"), message, 0)
	add_effect("stars", world_position, 0.82, Color("fff3a1"), "", 18)
	add_effect("ring", world_position, 0.38, Color("ffd458"), "", 0)

func play_dynamite(world_position: Vector2) -> void:
	add_effect("burst", world_position, 0.52, Color("ff7b38"), "", 24)
	add_effect("ring", world_position, 0.48, Color("ffd05b"), "", 0)
	add_effect("flash", Vector2.ZERO, 0.16, Color(1.0, 0.72, 0.30, 0.28), "", 0)

func play_dynamite_throw(start_position: Vector2, end_position: Vector2) -> void:
	effects.append({
		"type": "dynamite_throw",
		"position": end_position,
		"start": start_position,
		"end": end_position,
		"life": 0.88,
		"age": 0.0,
		"color": Color("ff7b38"),
		"text": "",
		"count": 0,
		"exploded": false,
	})

func play_combo(world_position: Vector2, combo_count: int) -> void:
	add_effect("score", world_position + Vector2(0.0, -65.0), 1.05, Color("7df4ff"), "双人连携 ×%d！" % combo_count, 0)
	add_effect("stars", world_position, 0.76, Color("83edff"), "", 15)

func play_level_event(title: String, world_position: Vector2) -> void:
	add_effect("score", world_position, 1.55, Color("fff0a0"), title, 0)
	add_effect("stars", world_position + Vector2(0.0, 40.0), 1.2, Color("ffd35f"), "", 28)
	add_effect("flash", Vector2.ZERO, 0.24, Color(0.40, 0.84, 1.0, 0.16), "", 0)

func play_penalty(world_position: Vector2, seconds: float) -> void:
	add_effect("score", world_position, 0.86, Color("ff9a78"), "-%.1f 秒" % seconds, 0)
	add_effect("ring", world_position, 0.28, Color("ff8066"), "", 0)

func add_effect(effect_type: String, world_position: Vector2, life: float, effect_color: Color, text_value: String, count: int) -> void:
	effects.append({
		"type": effect_type,
		"position": world_position,
		"life": life,
		"age": 0.0,
		"color": effect_color,
		"text": text_value,
		"count": count,
	})

func color_for_kind(kind: String) -> Color:
	match kind:
		"gem": return Color("70e8ff")
		"rock": return Color("aeb8c3")
		"mole": return Color("ffa7b9")
		"diamond_pig": return Color("76edff")
		"hazard_bomb": return Color("ff6848")
		"bag": return Color("c48cff")
		_: return Color("ffd05a")

func _draw() -> void:
	for effect: Dictionary in effects:
		var effect_type: String = String(effect.get("type", ""))
		var effect_position: Vector2 = effect.get("position", Vector2.ZERO) as Vector2
		var life: float = maxf(float(effect.get("life", 0.5)), 0.001)
		var progress: float = clampf(float(effect.get("age", 0.0)) / life, 0.0, 1.0)
		var effect_color: Color = effect.get("color", Color.WHITE) as Color
		match effect_type:
			"dynamite_throw":
				var throw_start: Vector2 = effect.get("start", Vector2.ZERO) as Vector2
				var throw_end: Vector2 = effect.get("end", Vector2.ZERO) as Vector2
				draw_dynamite_throw(throw_start, throw_end, progress)
			"burst", "stars":
				draw_burst(effect_position, progress, effect_color, int(effect.get("count", 12)), effect_type == "stars")
			"ring":
				var ring_color: Color = Color(effect_color, (1.0 - progress) * effect_color.a)
				draw_arc(effect_position, lerpf(10.0, 72.0, progress), 0.0, TAU, 40, ring_color, lerpf(6.0, 1.0, progress))
			"score":
				var score_color: Color = Color(effect_color, 1.0 - progress)
				var text_position: Vector2 = effect_position + Vector2(-130.0, -30.0 - progress * 72.0)
				draw_string(ThemeDB.fallback_font, text_position, String(effect.get("text", "")), HORIZONTAL_ALIGNMENT_CENTER, 260.0, 27, score_color)
			"flash":
				var flash_alpha: float = sin(progress * PI) * effect_color.a
				draw_rect(Rect2(0.0, 0.0, 1920.0, 1080.0), Color(effect_color, flash_alpha), true)

func draw_burst(center: Vector2, progress: float, effect_color: Color, count: int, star_shape: bool) -> void:
	for particle_index: int in range(count):
		var angle: float = TAU * float(particle_index) / float(maxi(count, 1)) + sin(float(particle_index) * 17.3) * 0.18
		var speed_factor: float = 0.72 + fmod(float(particle_index) * 0.371, 0.46)
		var distance: float = lerpf(4.0, 92.0 * speed_factor, progress)
		var gravity: Vector2 = Vector2(0.0, progress * progress * 42.0)
		var particle_position: Vector2 = center + Vector2(cos(angle), sin(angle)) * distance + gravity
		var alpha: float = (1.0 - progress) * effect_color.a
		var radius: float = lerpf(5.5, 1.2, progress) * (1.25 if star_shape else 1.0)
		draw_circle(particle_position, radius, Color(effect_color, alpha))
		if star_shape:
			draw_line(particle_position - Vector2(radius * 1.8, 0.0), particle_position + Vector2(radius * 1.8, 0.0), Color(1.0, 1.0, 0.92, alpha), 1.5)
			draw_line(particle_position - Vector2(0.0, radius * 1.8), particle_position + Vector2(0.0, radius * 1.8), Color(1.0, 1.0, 0.92, alpha), 1.5)

func draw_dynamite_throw(start_position: Vector2, end_position: Vector2, progress: float) -> void:
	const FLIGHT_PORTION: float = 0.52
	if progress < FLIGHT_PORTION:
		var flight_progress: float = progress / FLIGHT_PORTION
		var control_position: Vector2 = (start_position + end_position) * 0.5 + Vector2(0.0, -185.0)
		var dynamite_position: Vector2 = quadratic_bezier(start_position, control_position, end_position, flight_progress)
		var previous_position: Vector2 = quadratic_bezier(start_position, control_position, end_position, maxf(0.0, flight_progress - 0.04))
		for trail_index: int in range(6):
			var trail_progress: float = maxf(0.0, flight_progress - float(trail_index + 1) * 0.035)
			var trail_position: Vector2 = quadratic_bezier(start_position, control_position, end_position, trail_progress)
			var trail_alpha: float = (1.0 - float(trail_index) / 6.0) * 0.28
			draw_circle(trail_position, 4.5 - float(trail_index) * 0.45, Color(1.0, 0.72, 0.30, trail_alpha))
		var rotation_angle: float = (dynamite_position - previous_position).angle() + PI * 0.5 + flight_progress * TAU * 1.4
		draw_set_transform(dynamite_position, rotation_angle, Vector2.ONE)
		draw_rect(Rect2(-8.0, -21.0, 16.0, 42.0), Color("d94835"), true)
		draw_rect(Rect2(-5.0, -18.0, 4.0, 34.0), Color(1.0, 0.53, 0.34, 0.72), true)
		draw_line(Vector2(-7.0, -16.0), Vector2(7.0, -16.0), Color("702826"), 3.0)
		draw_line(Vector2(-7.0, 16.0), Vector2(7.0, 16.0), Color("702826"), 3.0)
		draw_polyline(PackedVector2Array([Vector2(0.0, -21.0), Vector2(7.0, -28.0), Vector2(11.0, -35.0)]), Color("5a4030"), 3.0)
		draw_circle(Vector2(11.0, -35.0), 5.0, Color("ffe36e"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var blast_progress: float = (progress - FLIGHT_PORTION) / (1.0 - FLIGHT_PORTION)
	var flash_alpha: float = (1.0 - blast_progress) * 0.72
	draw_circle(end_position, lerpf(18.0, 92.0, blast_progress), Color(1.0, 0.33, 0.08, flash_alpha * 0.56))
	draw_circle(end_position, lerpf(14.0, 54.0, blast_progress), Color(1.0, 0.86, 0.30, flash_alpha))
	draw_arc(end_position, lerpf(22.0, 115.0, blast_progress), 0.0, TAU, 44, Color(1.0, 0.76, 0.28, 1.0 - blast_progress), lerpf(9.0, 2.0, blast_progress))
	for ray_index: int in range(12):
		var ray_angle: float = TAU * float(ray_index) / 12.0
		var ray_start: Vector2 = end_position + Vector2.from_angle(ray_angle) * lerpf(25.0, 58.0, blast_progress)
		var ray_end: Vector2 = end_position + Vector2.from_angle(ray_angle) * lerpf(55.0, 148.0, blast_progress)
		draw_line(ray_start, ray_end, Color(1.0, 0.70, 0.20, 1.0 - blast_progress), lerpf(7.0, 1.5, blast_progress))

func quadratic_bezier(start_position: Vector2, control_position: Vector2, end_position: Vector2, progress: float) -> Vector2:
	var inverse: float = 1.0 - progress
	return inverse * inverse * start_position + 2.0 * inverse * progress * control_position + progress * progress * end_position
