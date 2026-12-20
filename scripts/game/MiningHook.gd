class_name MiningHook
extends Node2D
## Local hook state machine. Collision and scoring remain in the controller;
## MinerAnimator and HookVisual consume this state without owning gameplay.

signal launch_started(player_id: int)
signal launch_released(player_id: int)
signal empty_returned(player_id: int)
signal item_caught(player_id: int, world_position: Vector2)

enum State { SWINGING, WINDUP, SHOOTING, RETRACTING, CARRYING }

const MinerAnimatorScript: Script = preload("res://scripts/visual/MinerAnimator.gd")
const HookVisualScript: Script = preload("res://scripts/visual/HookVisual.gd")
const YIER_IDLE: Texture2D = preload("res://assets/characters/yier_idle.png")
const BUBU_IDLE: Texture2D = preload("res://assets/characters/bubu_idle.png")
const YIER_CAST: Texture2D = preload("res://assets/characters/yier_cast_hook.png")
const BUBU_CAST: Texture2D = preload("res://assets/characters/bubu_cast_hook.png")
const YIER_PULL: Texture2D = preload("res://assets/characters/yier_pull.png")
const BUBU_PULL: Texture2D = preload("res://assets/characters/bubu_pull.png")
const YIER_MISS: Texture2D = preload("res://assets/characters/yier_miss.png")
const BUBU_MISS: Texture2D = preload("res://assets/characters/bubu_miss.png")

const MIN_ANGLE: float = 0.33
const MAX_ANGLE: float = PI - 0.33
const LAUNCH_ACCEL_DURATION: float = 0.18
const ROPE_ORIGIN_LOCAL: Vector2 = Vector2(0.0, 54.0)
const SWING_LENGTH: float = 74.0
const TENSION_LENGTH: float = 58.0
const ACTION_AIM: int = 0
const ACTION_WINDUP: int = 1
const ACTION_FLIGHT: int = 2
const ACTION_PULL: int = 3
const ACTION_MISS: int = 4

var player_id: int = 1
var anchor: Vector2 = Vector2.ZERO
var hook_color: Color = Color.WHITE
var miner_name: String = "一二"
var state: int = State.SWINGING
var swing_angle: float = 1.55
var swing_direction: float = 1.0
var endpoint: Vector2 = Vector2.ZERO
var previous_endpoint: Vector2 = Vector2.ZERO
var shot_direction: Vector2 = Vector2.DOWN
var carried_item: MineItem
var animator: Node2D
var hook_visual: Node2D
var visual_time: float = 0.0
var empty_return: bool = false
var miss_pose_time: float = 0.0
var windup_time: float = 0.0
var shot_time: float = 0.0
var rope_wave: float = 0.0
var reel_rotation: float = 0.0
var impact_pulse_time: float = 0.0
var carry_weight_ratio: float = 0.0
var carry_team_pull: bool = false
var swing_speed: float = 0.66
var shoot_speed: float = 560.0
var empty_retract_speed: float = 820.0
var windup_duration: float = 0.18

func _ready() -> void:
	hook_visual = HookVisualScript.new() as Node2D
	hook_visual.name = "HookVisual"
	hook_visual.z_index = 0
	add_child(hook_visual)
	animator = MinerAnimatorScript.new() as Node2D
	animator.name = "MinerAnimator"
	animator.z_index = 2
	add_child(animator)
	animator.configure(player_id)
	refresh_visuals(0.0)

func configure(new_player_id: int, new_anchor: Vector2, new_name: String, new_color: Color) -> void:
	player_id = new_player_id
	anchor = new_anchor
	miner_name = new_name
	hook_color = new_color
	position = anchor
	endpoint = rope_origin_world() + Vector2(cos(swing_angle), sin(swing_angle)) * SWING_LENGTH
	previous_endpoint = endpoint
	if animator != null:
		animator.configure(player_id)
	refresh_visuals(0.0)

func set_world_miner_visible(is_visible: bool) -> void:
	if animator != null:
		animator.visible = is_visible

func rope_origin_world() -> Vector2:
	return anchor + ROPE_ORIGIN_LOCAL

func configure_motion(new_swing_speed: float, new_shoot_speed: float, new_empty_retract_speed: float, new_windup_duration: float) -> void:
	swing_speed = clampf(new_swing_speed, 0.1, 3.0)
	shoot_speed = clampf(new_shoot_speed, 100.0, 2000.0)
	empty_retract_speed = clampf(new_empty_retract_speed, 100.0, 2000.0)
	windup_duration = clampf(new_windup_duration, 0.02, 0.60)

func tick(delta: float, mine_rect: Rect2) -> void:
	visual_time += delta
	previous_endpoint = endpoint
	miss_pose_time = maxf(0.0, miss_pose_time - delta)
	impact_pulse_time = maxf(0.0, impact_pulse_time - delta)
	match state:
		State.SWINGING:
			swing_angle += swing_direction * swing_speed * delta
			if swing_angle >= MAX_ANGLE or swing_angle <= MIN_ANGLE:
				swing_angle = clampf(swing_angle, MIN_ANGLE, MAX_ANGLE)
				swing_direction *= -1.0
			shot_direction = Vector2(cos(swing_angle), sin(swing_angle))
			endpoint = rope_origin_world() + shot_direction * SWING_LENGTH
			reel_rotation = lerpf(reel_rotation, 0.0, minf(delta * 5.0, 1.0))
		State.WINDUP:
			windup_time = maxf(0.0, windup_time - delta)
			var windup_progress: float = 1.0 - windup_time / windup_duration
			endpoint = rope_origin_world() + shot_direction * lerpf(SWING_LENGTH, TENSION_LENGTH, sin(windup_progress * PI * 0.5))
			reel_rotation -= delta * 12.0
			if windup_time <= 0.0:
				state = State.SHOOTING
				shot_time = 0.0
				rope_wave = 1.0
				launch_released.emit(player_id)
		State.SHOOTING:
			shot_time += delta
			var launch_progress: float = clampf(shot_time / LAUNCH_ACCEL_DURATION, 0.0, 1.0)
			var smooth_launch: float = launch_progress * launch_progress * (3.0 - 2.0 * launch_progress)
			var launch_speed: float = shoot_speed * lerpf(0.32, 1.0, smooth_launch)
			endpoint += shot_direction * launch_speed * delta
			rope_wave = maxf(0.0, rope_wave - delta * 4.7)
			reel_rotation += delta * (12.0 + 20.0 * smooth_launch)
			if not mine_rect.grow(34.0).has_point(endpoint):
				begin_retract(true)
		State.RETRACTING:
			endpoint = endpoint.move_toward(rope_origin_world(), empty_retract_speed * delta)
			rope_wave = maxf(0.0, rope_wave - delta * 5.0)
			reel_rotation += delta * 19.0
			if endpoint.distance_to(rope_origin_world()) < 3.0:
				state = State.SWINGING
				swing_angle = atan2(shot_direction.y, shot_direction.x)
				if empty_return:
					miss_pose_time = 0.72
					empty_returned.emit(player_id)
		State.CARRYING:
			var reel_rate: float = lerpf(15.0, 6.0, carry_weight_ratio)
			reel_rotation += delta * reel_rate
	refresh_visuals(delta)

func release_hook() -> bool:
	if state != State.SWINGING:
		return false
	state = State.WINDUP
	empty_return = false
	miss_pose_time = 0.0
	windup_time = windup_duration
	shot_time = 0.0
	rope_wave = 0.55
	shot_direction = Vector2(cos(swing_angle), sin(swing_angle))
	previous_endpoint = endpoint
	launch_started.emit(player_id)
	refresh_visuals(0.0)
	return true

func distance_to_shot_path(world_point: Vector2) -> float:
	var closest_point: Vector2 = Geometry2D.get_closest_point_to_segment(world_point, previous_endpoint, endpoint)
	return closest_point.distance_to(world_point)

func apply_magnetic_assist(world_target: Vector2, strength_multiplier: float = 1.0) -> void:
	if state != State.SHOOTING:
		return
	var offset: Vector2 = world_target - endpoint
	if offset.length_squared() < 0.001:
		return
	var assist_strength: float = clampf(strength_multiplier, 0.1, 1.0)
	var assist_step: float = minf(offset.length() * 0.20, 6.0) * assist_strength
	endpoint += offset.normalized() * assist_step
	refresh_visuals(0.0)

func attach_item(item: MineItem) -> void:
	carried_item = item
	state = State.CARRYING
	empty_return = false
	rope_wave = 0.85
	impact_pulse_time = 0.12
	carry_weight_ratio = clampf((item.weight - 0.45) / 7.8, 0.0, 1.0)
	carry_team_pull = item.hook_owners.size() >= 2
	follow_item(item.position)
	item_caught.emit(player_id, item.position)
	refresh_visuals(0.0)

func set_pull_feedback(item_weight: float, is_team_pull: bool) -> void:
	carry_weight_ratio = clampf((item_weight - 0.45) / 7.8, 0.0, 1.0)
	carry_team_pull = is_team_pull

func follow_item(item_position: Vector2) -> void:
	endpoint = item_position
	refresh_visuals(0.0)

func finish_delivery() -> void:
	if animator != null:
		animator.play_delivery()
	begin_retract(false)

func play_dynamite_reaction() -> void:
	if animator != null:
		animator.call("play_dynamite_throw")

func react_to_hazard() -> void:
	begin_retract(false)
	miss_pose_time = 0.72
	impact_pulse_time = 0.42
	refresh_visuals(0.0)

func begin_retract(was_empty: bool = false) -> void:
	carried_item = null
	empty_return = was_empty
	windup_time = 0.0
	shot_time = 0.0
	carry_weight_ratio = 0.0
	carry_team_pull = false
	if state != State.SWINGING:
		state = State.RETRACTING
	refresh_visuals(0.0)

func texture_for_current_state() -> Texture2D:
	var use_yier: bool = player_id == 1
	if state == State.CARRYING:
		return YIER_PULL if use_yier else BUBU_PULL
	if state == State.WINDUP or state == State.SHOOTING:
		return YIER_CAST if use_yier else BUBU_CAST
	if state == State.RETRACTING and (empty_return or miss_pose_time > 0.0):
		return YIER_MISS if use_yier else BUBU_MISS
	if state == State.SWINGING and miss_pose_time > 0.0:
		return YIER_MISS if use_yier else BUBU_MISS
	return YIER_IDLE if use_yier else BUBU_IDLE

func refresh_visuals(delta: float) -> void:
	var action: int = ACTION_AIM
	var progress: float = 0.0
	match state:
		State.WINDUP:
			action = ACTION_WINDUP
			progress = 1.0 - windup_time / maxf(windup_duration, 0.001)
		State.SHOOTING:
			action = ACTION_FLIGHT
			progress = clampf(shot_time / 0.24, 0.0, 1.0)
		State.CARRYING:
			action = ACTION_PULL
		State.RETRACTING:
			action = ACTION_MISS if empty_return else ACTION_AIM
		State.SWINGING:
			action = ACTION_MISS if miss_pose_time > 0.0 else ACTION_AIM
	if animator != null:
		animator.tick(delta, action, shot_direction, progress, carry_weight_ratio, carry_team_pull)
	if hook_visual != null:
		hook_visual.set_frame(endpoint - anchor, state, shot_direction, shot_time, reel_rotation, rope_wave, impact_pulse_time, visual_time, carry_weight_ratio, carry_team_pull)
