class_name MineSpawnSpec
extends RefCounted
## Immutable level-data record.  Adding a new mineral never requires changing
## hook or controller code.

var kind: String
var world_position: Vector2
var value: int
var weight: float
var team_lift: bool
var motion_kind: String
var motion_amplitude: float
var motion_speed: float

func _init(new_kind: String, new_position: Vector2, new_value: int, new_weight: float, requires_team_lift: bool = false, new_motion_kind: String = "static", new_motion_amplitude: float = 0.0, new_motion_speed: float = 0.0) -> void:
	kind = new_kind
	world_position = new_position
	value = new_value
	weight = new_weight
	team_lift = requires_team_lift
	motion_kind = new_motion_kind
	motion_amplitude = new_motion_amplitude
	motion_speed = new_motion_speed
