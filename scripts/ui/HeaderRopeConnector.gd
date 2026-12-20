class_name HeaderRopeConnector
extends Control
## Visual bridge between the character portraits and world-space hook ropes.

const P1_PORT_X: float = 680.0
const P2_PORT_X: float = 1122.0
const PORT_Y: float = 244.0

var visual_time: float = 0.0
var player_states: Array[int] = [0, 0]
var grip_points: Array[Vector2] = [Vector2(702.0, 136.0), Vector2(1102.0, 136.0)]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	visual_time += delta
	queue_redraw()

func set_state(player_index: int, hook_state: int) -> void:
	if player_index < 0 or player_index >= player_states.size():
		return
	player_states[player_index] = hook_state

func set_grip_point(player_index: int, grip_point: Vector2) -> void:
	if player_index < 0 or player_index >= grip_points.size():
		return
	grip_points[player_index] = grip_point

func _draw() -> void:
	draw_player_connector(P1_PORT_X, 1.0, player_states[0], Color("72e7f4"), grip_points[0], Color("fff8ed"))
	draw_player_connector(P2_PORT_X, -1.0, player_states[1], Color("ffb56b"), grip_points[1], Color("d99578"))

func draw_player_connector(port_x: float, side: float, hook_state: int, accent: Color, grip_point: Vector2, hand_color: Color) -> void:
	var strain: float = 1.0 if hook_state == 4 else (0.65 if hook_state == 2 else 0.0)
	var vibration: float = sin(visual_time * 18.0 + port_x * 0.01) * 1.4 * strain
	var character_side: Vector2 = grip_point + Vector2(0.0, vibration * 0.18)
	var reel_center: Vector2 = Vector2(port_x, 203.0)
	var first_bend: Vector2 = character_side.lerp(reel_center, 0.36) + Vector2(side * 7.0, 0.0)
	var second_bend: Vector2 = character_side.lerp(reel_center, 0.72) + Vector2(side * 3.0, 0.0)
	var upper_rope: PackedVector2Array = PackedVector2Array([
		character_side,
		first_bend,
		second_bend,
		reel_center,
	])
	draw_polyline(upper_rope, Color(0.10, 0.065, 0.035, 0.90), 8.0, true)
	draw_polyline(upper_rope, Color("e8d8ae"), 3.0, true)
	# The small hand cap deliberately overlaps the opaque character art.  It hides
	# transparent padding in the PNG and makes the rope read as being held.
	draw_circle(character_side, 7.0, Color("4a2c20"))
	draw_circle(character_side, 5.2, hand_color)
	draw_circle(character_side + Vector2(-side * 1.5, -1.5), 1.6, Color(1.0, 0.94, 0.82, 0.85))
	draw_circle(reel_center + Vector2(3.0, 4.0), 22.0, Color(0.08, 0.045, 0.02, 0.36))
	draw_circle(reel_center, 19.0, Color("593821"))
	draw_circle(reel_center, 13.0, Color("c89950"))
	draw_circle(reel_center, 6.0, Color("352117"))
	var reel_angle: float = visual_time * (8.0 if hook_state == 2 or hook_state == 4 else 1.5)
	for spoke_index: int in range(3):
		var spoke_angle: float = reel_angle + TAU * float(spoke_index) / 3.0
		var spoke_end: Vector2 = reel_center + Vector2(cos(spoke_angle), sin(spoke_angle)) * 10.0
		draw_line(reel_center, spoke_end, Color("fff0bc"), 2.0)
	var lower_rope: PackedVector2Array = PackedVector2Array([
		reel_center + Vector2(0.0, 15.0),
		Vector2(port_x + vibration * 0.3, 224.0),
		Vector2(port_x, PORT_Y),
	])
	draw_polyline(lower_rope, Color(0.08, 0.05, 0.03, 0.90), 8.0, true)
	draw_polyline(lower_rope, Color("eadbb7"), 3.0, true)
	draw_rect(Rect2(port_x - 17.0, 226.0, 34.0, 11.0), Color("57351f"), true)
	draw_line(Vector2(port_x - 14.0, 228.0), Vector2(port_x + 14.0, 228.0), accent.lightened(0.18), 2.5)
	if hook_state == 2:
		draw_arc(Vector2(port_x, 235.0), 20.0 + sin(visual_time * 10.0) * 2.0, 0.0, TAU, 24, Color(accent, 0.30), 2.5)
