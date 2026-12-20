class_name MinerAnimator
extends Node2D
## Texture-pose and layered limb animator for one miner. Gameplay never reads
## these values; MiningHook only sends a compact action snapshot each frame.

enum Action { AIM, WINDUP, FLIGHT, PULL, MISS }

const YIER_IDLE: Texture2D = preload("res://assets/characters/yier_idle.png")
const BUBU_IDLE: Texture2D = preload("res://assets/characters/bubu_idle.png")
const YIER_CAST: Texture2D = preload("res://assets/characters/yier_cast_hook.png")
const BUBU_CAST: Texture2D = preload("res://assets/characters/bubu_cast_hook.png")
const YIER_PULL: Texture2D = preload("res://assets/characters/yier_pull.png")
const BUBU_PULL: Texture2D = preload("res://assets/characters/bubu_pull.png")
const YIER_MISS: Texture2D = preload("res://assets/characters/yier_miss.png")
const BUBU_MISS: Texture2D = preload("res://assets/characters/bubu_miss.png")

const IDLE_ART_SCALE: float = 0.116
const PULL_ART_SCALE: float = 0.122

var player_id: int = 1
var action: int = Action.AIM
var shot_direction: Vector2 = Vector2.DOWN
var action_progress: float = 0.0
var weight_ratio: float = 0.0
var team_pull: bool = false
var visual_time: float = 0.0
var celebration_time: float = 0.0
var dynamite_throw_time: float = 0.0
var sprite: Sprite2D
var left_arm: Line2D
var right_arm: Line2D
var left_hand: Polygon2D
var right_hand: Polygon2D

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.name = "CharacterArt"
	sprite.position = Vector2(0.0, -6.0)
	sprite.scale = Vector2.ONE * IDLE_ART_SCALE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.z_index = 2
	add_child(sprite)
	left_arm = make_arm("LeftArm")
	right_arm = make_arm("RightArm")
	left_hand = make_hand("LeftHand")
	right_hand = make_hand("RightHand")
	refresh_texture()

func configure(new_player_id: int) -> void:
	player_id = new_player_id
	refresh_layer_colors()
	refresh_texture()

func refresh_layer_colors() -> void:
	if left_arm != null:
		var arm_color: Color = Color("f7eee1") if player_id == 1 else Color("bd7659")
		left_arm.default_color = arm_color
		right_arm.default_color = arm_color
	if left_hand != null:
		var hand_color: Color = Color("ffd9bd") if player_id == 1 else Color("e4a080")
		left_hand.color = hand_color
		right_hand.color = hand_color

func tick(delta: float, new_action: int, new_direction: Vector2, progress: float, new_weight_ratio: float, is_team_pull: bool) -> void:
	visual_time += delta
	action = new_action
	shot_direction = new_direction
	action_progress = clampf(progress, 0.0, 1.0)
	weight_ratio = clampf(new_weight_ratio, 0.0, 1.0)
	team_pull = is_team_pull
	celebration_time = maxf(0.0, celebration_time - delta)
	dynamite_throw_time = maxf(0.0, dynamite_throw_time - delta)
	update_body_transform()
	update_layered_arms()
	refresh_texture()
	queue_redraw()

func play_delivery() -> void:
	celebration_time = 0.62

func play_dynamite_throw() -> void:
	dynamite_throw_time = 0.58

func current_texture() -> Texture2D:
	var use_yier: bool = player_id == 1
	if dynamite_throw_time > 0.0:
		return YIER_CAST if use_yier else BUBU_CAST
	match action:
		Action.WINDUP, Action.FLIGHT:
			return YIER_CAST if use_yier else BUBU_CAST
		Action.PULL:
			return YIER_PULL if use_yier else BUBU_PULL
		Action.MISS:
			return YIER_MISS if use_yier else BUBU_MISS
		_:
			return YIER_IDLE if use_yier else BUBU_IDLE

func refresh_texture() -> void:
	if sprite != null:
		sprite.texture = current_texture()

func update_body_transform() -> void:
	if sprite == null:
		return
	var bob: float = sin(visual_time * 2.5 + float(player_id)) * 1.5
	var offset: Vector2 = Vector2(0.0, -6.0 + bob)
	var stretch: float = 0.0
	var rotation_amount: float = 0.0
	match action:
		Action.AIM:
			rotation_amount = shot_direction.x * 0.018
		Action.WINDUP:
			var tension: float = sin(action_progress * PI)
			offset -= shot_direction * 8.0 * tension
			stretch = -0.045 * tension
			rotation_amount = -shot_direction.x * 0.045 * tension
		Action.FLIGHT:
			var recoil: float = 1.0 - action_progress
			offset -= shot_direction * 12.0 * recoil
			stretch = 0.055 * recoil
			rotation_amount = shot_direction.x * 0.035 * recoil
		Action.PULL:
			var strain: float = weight_ratio
			var tug: float = sin(visual_time * lerpf(7.0, 12.0, 1.0 - strain))
			offset += Vector2(-shot_direction.x * 5.0 * strain, 3.0 + tug * lerpf(1.2, 3.2, strain))
			stretch = -0.035 * strain + tug * 0.008
			rotation_amount = -shot_direction.x * 0.07 * strain
		Action.MISS:
			offset.y += 3.0
	if dynamite_throw_time > 0.0:
		var throw_progress: float = 1.0 - dynamite_throw_time / 0.58
		offset.y -= sin(throw_progress * PI) * 13.0
		rotation_amount += sin(throw_progress * PI) * (0.09 if player_id == 1 else -0.09)
		stretch += sin(throw_progress * PI) * 0.05
	if celebration_time > 0.0:
		var celebration_progress: float = 1.0 - celebration_time / 0.62
		offset.y -= sin(celebration_progress * PI) * 15.0
		rotation_amount += sin(celebration_progress * TAU) * 0.045
	stretch += sin(visual_time * 4.0) * 0.008
	var base_scale: float = PULL_ART_SCALE if action == Action.PULL else IDLE_ART_SCALE
	sprite.position = offset
	sprite.rotation = rotation_amount
	sprite.scale = Vector2(base_scale * (1.0 - stretch), base_scale * (1.0 + stretch))

func update_layered_arms() -> void:
	if left_arm == null:
		return
	var show_arms: bool = dynamite_throw_time > 0.0 or action == Action.WINDUP or action == Action.FLIGHT or action == Action.PULL
	left_arm.visible = show_arms
	right_arm.visible = show_arms
	left_hand.visible = show_arms
	right_hand.visible = show_arms
	if not show_arms:
		return
	var shoulder_left: Vector2 = Vector2(-17.0, 4.0)
	var shoulder_right: Vector2 = Vector2(17.0, 4.0)
	var grip_left: Vector2 = Vector2(-7.0, 35.0)
	var grip_right: Vector2 = Vector2(7.0, 35.0)
	if dynamite_throw_time > 0.0:
		var throw_progress: float = 1.0 - dynamite_throw_time / 0.58
		var release_arc: float = sin(throw_progress * PI)
		grip_left = Vector2(-8.0, -22.0 - release_arc * 10.0)
		grip_right = Vector2(8.0, -27.0 - release_arc * 13.0)
	elif action == Action.WINDUP:
		var windup: float = sin(action_progress * PI)
		grip_left += Vector2(-shot_direction.x * 9.0, -8.0 * windup)
		grip_right += Vector2(-shot_direction.x * 6.0, -5.0 * windup)
	elif action == Action.FLIGHT:
		grip_left += shot_direction * 4.0
		grip_right += shot_direction * 6.0
	else:
		var hand_cycle: float = sin(visual_time * lerpf(11.0, 6.5, weight_ratio)) * lerpf(4.0, 9.0, weight_ratio)
		grip_left.y += hand_cycle
		grip_right.y -= hand_cycle
		grip_left.x -= shot_direction.x * weight_ratio * 4.0
		grip_right.x -= shot_direction.x * weight_ratio * 4.0
	left_arm.points = PackedVector2Array([shoulder_left, (shoulder_left + grip_left) * 0.5 + Vector2(-4.0, 1.0), grip_left])
	right_arm.points = PackedVector2Array([shoulder_right, (shoulder_right + grip_right) * 0.5 + Vector2(4.0, 1.0), grip_right])
	left_hand.position = grip_left
	right_hand.position = grip_right

func make_arm(arm_name: String) -> Line2D:
	var arm: Line2D = Line2D.new()
	arm.name = arm_name
	arm.width = 8.0
	arm.default_color = Color("f7eee1") if player_id == 1 else Color("bd7659")
	arm.begin_cap_mode = Line2D.LINE_CAP_ROUND
	arm.end_cap_mode = Line2D.LINE_CAP_ROUND
	arm.joint_mode = Line2D.LINE_JOINT_ROUND
	arm.z_index = 3
	add_child(arm)
	return arm

func make_hand(hand_name: String) -> Polygon2D:
	var hand: Polygon2D = Polygon2D.new()
	hand.name = hand_name
	var points: PackedVector2Array = PackedVector2Array()
	for point_index: int in range(12):
		var angle: float = TAU * float(point_index) / 12.0
		points.append(Vector2(cos(angle), sin(angle)) * 5.5)
	hand.polygon = points
	hand.color = Color("ffd9bd") if player_id == 1 else Color("e4a080")
	hand.z_index = 4
	add_child(hand)
	return hand

func _draw() -> void:
	if dynamite_throw_time > 0.0:
		var throw_progress: float = 1.0 - dynamite_throw_time / 0.58
		var arc_alpha: float = sin(throw_progress * PI) * 0.55
		draw_arc(Vector2(0.0, -20.0), 45.0, -2.65, -0.55, 22, Color(1.0, 0.88, 0.48, arc_alpha), 3.0)
	if action == Action.PULL and weight_ratio > 0.58:
		var sweat_phase: float = fmod(visual_time * 1.8, 1.0)
		var sweat_position: Vector2 = Vector2(33.0, -31.0 + sweat_phase * 17.0)
		draw_circle(sweat_position, 4.5 * (1.0 - sweat_phase * 0.35), Color(0.48, 0.87, 1.0, 0.9 - sweat_phase * 0.5))
		for line_index: int in range(3):
			var line_y: float = -10.0 + float(line_index) * 11.0
			draw_line(Vector2(-47.0, line_y), Vector2(-35.0 - weight_ratio * 8.0, line_y), Color(1.0, 0.93, 0.65, 0.45), 2.0)
	if team_pull and action == Action.PULL:
		var heart_y: float = -58.0 - absf(sin(visual_time * 3.0)) * 7.0
		draw_circle(Vector2(0.0, heart_y), 8.0, Color(1.0, 0.45, 0.57, 0.72))
		draw_circle(Vector2(-5.0, heart_y - 4.0), 5.0, Color(1.0, 0.55, 0.65, 0.82))
		draw_circle(Vector2(5.0, heart_y - 4.0), 5.0, Color(1.0, 0.55, 0.65, 0.82))
