class_name HookVisual
extends Node2D
## Pure rendering companion for MiningHook. It turns the hook state snapshot
## into a layered reel, curved rope, launch trail and weight-dependent tension.

const ROPE_ORIGIN_LOCAL: Vector2 = Vector2(0.0, 54.0)

var local_endpoint: Vector2 = ROPE_ORIGIN_LOCAL + Vector2.DOWN * 74.0
var state: int = 0
var shot_direction: Vector2 = Vector2.DOWN
var shot_time: float = 0.0
var reel_rotation: float = 0.0
var rope_wave: float = 0.0
var impact_pulse_time: float = 0.0
var visual_time: float = 0.0
var weight_ratio: float = 0.0
var team_pull: bool = false

func set_frame(new_endpoint: Vector2, new_state: int, new_direction: Vector2, new_shot_time: float, new_reel_rotation: float, new_rope_wave: float, new_impact_time: float, new_visual_time: float, new_weight_ratio: float, is_team_pull: bool) -> void:
	local_endpoint = new_endpoint
	state = new_state
	shot_direction = new_direction
	shot_time = new_shot_time
	reel_rotation = new_reel_rotation
	rope_wave = new_rope_wave
	impact_pulse_time = new_impact_time
	visual_time = new_visual_time
	weight_ratio = clampf(new_weight_ratio, 0.0, 1.0)
	team_pull = is_team_pull
	queue_redraw()

func _draw() -> void:
	draw_ellipse(Vector2(8.0, 60.0), 63.0, 14.0, Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(Rect2(-45.0, 48.0, 90.0, 9.0), Color("85542d"), true)
	draw_rect(Rect2(-45.0, 48.0, 90.0, 3.0), Color("e3ad56"), true)
	draw_circle(Vector2(0.0, 43.0), 18.0, Color("4f3525"))
	draw_circle(Vector2(0.0, 43.0), 12.0, Color("c69b53"))
	draw_circle(Vector2(0.0, 43.0), 5.0, Color("2d1e17"))
	for spoke_index: int in range(3):
		var spoke_angle: float = reel_rotation + TAU * float(spoke_index) / 3.0
		var spoke_end: Vector2 = Vector2(cos(spoke_angle), sin(spoke_angle)) * 10.0 + Vector2(0.0, 43.0)
		draw_line(Vector2(0.0, 43.0), spoke_end, Color("fff0bc"), 2.0)
	if state == 0:
		for guide_index: int in range(4):
			var guide_start: Vector2 = local_endpoint + shot_direction * (22.0 + float(guide_index) * 24.0)
			var guide_end: Vector2 = guide_start + shot_direction * 10.0
			draw_line(guide_start, guide_end, Color(0.83, 0.94, 0.91, 0.18 - float(guide_index) * 0.025), 2.0)
	var rope_points: PackedVector2Array = make_rope_points(ROPE_ORIGIN_LOCAL, local_endpoint)
	var outer_width: float = lerpf(6.0, 9.0, weight_ratio)
	var rope_color: Color = Color("5d4934").lerp(Color("a34632"), weight_ratio * 0.70)
	draw_polyline(rope_points, Color(0.05, 0.04, 0.03, 0.38), outer_width + 3.0, true)
	draw_polyline(rope_points, rope_color, outer_width, true)
	draw_polyline(rope_points, Color("f1dfb5"), 2.6, true)
	if weight_ratio > 0.55:
		draw_polyline(rope_points, Color(1.0, 0.42, 0.22, (weight_ratio - 0.55) * 0.55), 1.5, true)
	if state == 2 and shot_time < 0.30:
		var trail_alpha: float = (0.30 - shot_time) / 0.30
		for ghost_index: int in range(1, 4):
			var ghost_position: Vector2 = local_endpoint - shot_direction * float(ghost_index) * 22.0
			draw_circle(ghost_position, 8.5 - float(ghost_index) * 1.7, Color(0.80, 0.92, 0.96, trail_alpha * (0.25 - float(ghost_index) * 0.045)))
	var hook_direction: Vector2 = (local_endpoint - ROPE_ORIGIN_LOCAL).normalized()
	if hook_direction.length_squared() < 0.001:
		hook_direction = shot_direction
	var hook_wobble: float = 0.0
	if state == 2 and shot_time < 0.28:
		hook_wobble = sin(shot_time * 39.0) * 0.08 * (0.28 - shot_time) / 0.28
	var impact_scale: float = 1.0
	if impact_pulse_time > 0.0:
		var impact_progress: float = 1.0 - impact_pulse_time / 0.12
		impact_scale += sin(impact_progress * PI) * 0.14
	draw_hook_head(local_endpoint, hook_direction.angle() - PI * 0.5 + hook_wobble, impact_scale)
	if team_pull:
		draw_arc(local_endpoint, 20.0 + sin(visual_time * 5.0) * 2.0, 0.0, TAU, 24, Color(0.47, 0.92, 1.0, 0.55), 3.0)

func make_rope_points(rope_start: Vector2, rope_end: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var rope_direction: Vector2 = (rope_end - rope_start).normalized()
	if rope_direction.length_squared() < 0.001:
		rope_direction = shot_direction
	var rope_normal: Vector2 = rope_direction.orthogonal()
	var distance: float = rope_start.distance_to(rope_end)
	var curve_amount: float = 8.0 + sin(visual_time * 2.5) * 2.0
	if state == 1:
		curve_amount = 20.0
	elif state == 2:
		curve_amount = 4.0 + rope_wave * 18.0 * sin(visual_time * 35.0)
	elif state == 3:
		curve_amount = 3.0 + rope_wave * 10.0 * sin(visual_time * 28.0)
	elif state == 4:
		curve_amount = lerpf(5.0, 0.8, weight_ratio)
	curve_amount *= clampf(distance / 180.0, 0.35, 1.0)
	var control: Vector2 = (rope_start + rope_end) * 0.5 + rope_normal * curve_amount
	for point_index: int in range(13):
		var t: float = float(point_index) / 12.0
		var inverse_t: float = 1.0 - t
		points.append(inverse_t * inverse_t * rope_start + 2.0 * inverse_t * t * control + t * t * rope_end)
	return points

func draw_hook_head(hook_position: Vector2, hook_rotation: float, hook_scale: float) -> void:
	draw_set_transform(hook_position, hook_rotation, Vector2.ONE * hook_scale)
	var claw_spread: float = 0.13 if state == 2 else (-0.07 if state == 4 else 0.03)
	draw_circle(Vector2(2.0, 3.0), 15.0, Color(0.0, 0.0, 0.0, 0.24))
	draw_circle(Vector2.ZERO, 11.0, Color("a3bac4"))
	draw_circle(Vector2(-2.5, -3.5), 3.5, Color("f2fbff"))
	draw_arc(Vector2(-8.0, 9.0), 15.0, -0.16 - claw_spread, PI * 0.82 + claw_spread, 20, Color("b9d1da"), 5.0)
	draw_arc(Vector2(8.0, 9.0), 15.0, PI * 0.18 - claw_spread, PI * 1.16 + claw_spread, 20, Color("b9d1da"), 5.0)
	draw_arc(Vector2.ZERO, 11.0, PI * 1.05, PI * 1.85, 12, Color("eef9fc"), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0)
