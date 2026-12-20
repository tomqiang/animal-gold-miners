class_name GoldMinerSettings
extends RefCounted
## Runtime-tunable gameplay settings.  The controller owns one instance and
## passes only the values each subsystem needs, keeping UI and hook code decoupled.

const CONFIG_PATH: String = "user://gold_miner_settings.cfg"
const CONFIG_VERSION: int = 3

const DEFAULT_SWING_SPEED: float = 0.66
const DEFAULT_SHOOT_SPEED: float = 560.0
const DEFAULT_EMPTY_RETRACT_SPEED: float = 820.0
const DEFAULT_WINDUP_DURATION: float = 0.18
const DEFAULT_ITEM_PULL_MULTIPLIER: float = 1.0
const DEFAULT_LEVEL_TIME_MULTIPLIER: float = 1.0
const DEFAULT_GOAL_MULTIPLIER: float = 1.0
const DEFAULT_INITIAL_DYNAMITE: int = 2
const DEFAULT_FULLSCREEN: bool = true
const DEFAULT_SOUND_VOLUME: float = 0.85
const DEFAULT_DIFFICULTY_ID: String = "easy"

var swing_speed: float = DEFAULT_SWING_SPEED
var shoot_speed: float = DEFAULT_SHOOT_SPEED
var empty_retract_speed: float = DEFAULT_EMPTY_RETRACT_SPEED
var windup_duration: float = DEFAULT_WINDUP_DURATION
var item_pull_multiplier: float = DEFAULT_ITEM_PULL_MULTIPLIER
var level_time_multiplier: float = DEFAULT_LEVEL_TIME_MULTIPLIER
var goal_multiplier: float = DEFAULT_GOAL_MULTIPLIER
var initial_dynamite: int = DEFAULT_INITIAL_DYNAMITE
var fullscreen: bool = DEFAULT_FULLSCREEN
var sound_volume: float = DEFAULT_SOUND_VOLUME
var difficulty_id: String = DEFAULT_DIFFICULTY_ID

func reset_defaults() -> void:
	swing_speed = DEFAULT_SWING_SPEED
	shoot_speed = DEFAULT_SHOOT_SPEED
	empty_retract_speed = DEFAULT_EMPTY_RETRACT_SPEED
	windup_duration = DEFAULT_WINDUP_DURATION
	item_pull_multiplier = DEFAULT_ITEM_PULL_MULTIPLIER
	level_time_multiplier = DEFAULT_LEVEL_TIME_MULTIPLIER
	goal_multiplier = DEFAULT_GOAL_MULTIPLIER
	initial_dynamite = DEFAULT_INITIAL_DYNAMITE
	fullscreen = DEFAULT_FULLSCREEN
	sound_volume = DEFAULT_SOUND_VOLUME
	difficulty_id = DEFAULT_DIFFICULTY_ID

func apply_values(values: Dictionary) -> void:
	if values.has("swing_speed"):
		swing_speed = float(values["swing_speed"])
	if values.has("shoot_speed"):
		shoot_speed = float(values["shoot_speed"])
	if values.has("empty_retract_speed"):
		empty_retract_speed = float(values["empty_retract_speed"])
	if values.has("windup_duration"):
		windup_duration = float(values["windup_duration"])
	if values.has("item_pull_multiplier"):
		item_pull_multiplier = float(values["item_pull_multiplier"])
	if values.has("level_time_multiplier"):
		level_time_multiplier = float(values["level_time_multiplier"])
	if values.has("goal_multiplier"):
		goal_multiplier = float(values["goal_multiplier"])
	if values.has("initial_dynamite"):
		initial_dynamite = int(values["initial_dynamite"])
	if values.has("fullscreen"):
		fullscreen = bool(values["fullscreen"])
	if values.has("sound_volume"):
		sound_volume = float(values["sound_volume"])
	if values.has("difficulty_id"):
		difficulty_id = String(values["difficulty_id"])
	sanitize()

func sanitize() -> void:
	swing_speed = clampf(swing_speed, 0.30, 1.10)
	shoot_speed = clampf(shoot_speed, 300.0, 900.0)
	empty_retract_speed = clampf(empty_retract_speed, 500.0, 1100.0)
	windup_duration = clampf(windup_duration, 0.08, 0.35)
	item_pull_multiplier = clampf(item_pull_multiplier, 0.65, 1.60)
	level_time_multiplier = clampf(level_time_multiplier, 0.70, 1.60)
	goal_multiplier = clampf(goal_multiplier, 0.65, 1.50)
	initial_dynamite = clampi(initial_dynamite, 0, 6)
	sound_volume = clampf(sound_volume, 0.0, 1.0)
	if difficulty_id != "normal" and difficulty_id != "hard" and difficulty_id != "extreme":
		difficulty_id = "easy"

func to_dictionary() -> Dictionary:
	return {
		"swing_speed": swing_speed,
		"shoot_speed": shoot_speed,
		"empty_retract_speed": empty_retract_speed,
		"windup_duration": windup_duration,
		"item_pull_multiplier": item_pull_multiplier,
		"level_time_multiplier": level_time_multiplier,
		"goal_multiplier": goal_multiplier,
		"initial_dynamite": initial_dynamite,
		"fullscreen": fullscreen,
		"sound_volume": sound_volume,
		"difficulty_id": difficulty_id,
	}

static func default_dictionary() -> Dictionary:
	return {
		"swing_speed": DEFAULT_SWING_SPEED,
		"shoot_speed": DEFAULT_SHOOT_SPEED,
		"empty_retract_speed": DEFAULT_EMPTY_RETRACT_SPEED,
		"windup_duration": DEFAULT_WINDUP_DURATION,
		"item_pull_multiplier": DEFAULT_ITEM_PULL_MULTIPLIER,
		"level_time_multiplier": DEFAULT_LEVEL_TIME_MULTIPLIER,
		"goal_multiplier": DEFAULT_GOAL_MULTIPLIER,
		"initial_dynamite": DEFAULT_INITIAL_DYNAMITE,
		"fullscreen": DEFAULT_FULLSCREEN,
		"sound_volume": DEFAULT_SOUND_VOLUME,
		"difficulty_id": DEFAULT_DIFFICULTY_ID,
	}

func load_from_disk() -> void:
	var config: ConfigFile = ConfigFile.new()
	var load_status: Error = config.load(CONFIG_PATH)
	if load_status != OK:
		return
	var loaded_version: int = int(config.get_value("meta", "version", 1))
	apply_values({
		"swing_speed": config.get_value("hook", "swing_speed", swing_speed),
		"shoot_speed": config.get_value("hook", "shoot_speed", shoot_speed),
		"empty_retract_speed": config.get_value("hook", "empty_retract_speed", empty_retract_speed),
		"windup_duration": config.get_value("hook", "windup_duration", windup_duration),
		"item_pull_multiplier": config.get_value("gameplay", "item_pull_multiplier", item_pull_multiplier),
		"level_time_multiplier": config.get_value("gameplay", "level_time_multiplier", level_time_multiplier),
		"goal_multiplier": config.get_value("gameplay", "goal_multiplier", goal_multiplier),
		"initial_dynamite": config.get_value("gameplay", "initial_dynamite", initial_dynamite),
		"fullscreen": config.get_value("display", "fullscreen", fullscreen),
		"sound_volume": config.get_value("audio", "sound_volume", sound_volume),
		"difficulty_id": config.get_value("gameplay", "difficulty_id", difficulty_id),
	})
	if loaded_version < CONFIG_VERSION:
		if loaded_version < 2:
			migrate_legacy_speed_settings()
		if loaded_version < 3:
			migrate_fast_empty_return()
		save_to_disk()

func migrate_legacy_speed_settings() -> void:
	# Version 2 intentionally slows the whole throw rhythm. Multiplying instead
	# of replacing preserves a player's relative custom preferences.
	swing_speed *= 0.78
	shoot_speed *= 0.74
	empty_retract_speed *= 0.80
	windup_duration = maxf(windup_duration, DEFAULT_WINDUP_DURATION)
	sanitize()

func migrate_fast_empty_return() -> void:
	# Missing a target should not create dead time. This only speeds up the
	# no-item return; aiming and outward travel remain deliberately slower.
	empty_retract_speed *= 1.24
	sanitize()

func save_to_disk() -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "version", CONFIG_VERSION)
	config.set_value("hook", "swing_speed", swing_speed)
	config.set_value("hook", "shoot_speed", shoot_speed)
	config.set_value("hook", "empty_retract_speed", empty_retract_speed)
	config.set_value("hook", "windup_duration", windup_duration)
	config.set_value("gameplay", "item_pull_multiplier", item_pull_multiplier)
	config.set_value("gameplay", "level_time_multiplier", level_time_multiplier)
	config.set_value("gameplay", "goal_multiplier", goal_multiplier)
	config.set_value("gameplay", "initial_dynamite", initial_dynamite)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("audio", "sound_volume", sound_volume)
	config.set_value("gameplay", "difficulty_id", difficulty_id)
	return config.save(CONFIG_PATH)
