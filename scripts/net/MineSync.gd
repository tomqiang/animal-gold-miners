class_name MineSync
extends Node
## Two-device play for GoldMinerController.
##
## The host (the device that opened the room) runs the real mine.  The other
## device is a replica: it draws the same mine, keeps the clock, hooks and
## moving pigs running between snapshots, and sends what its player wants to do.
## Everything the host shows through controller.fx() is mirrored to the replica.

const SNAPSHOT_INTERVAL: float = 0.05
const PAUSED_INTERVAL: float = 0.5
const PREDICT_TIME: float = 0.7
const FULL_VARS: Array[String] = [
	"current_level", "level_money", "run_money", "level_start_money", "p1_money", "p2_money",
	"time_left", "p1_dynamite", "p2_dynamite", "pull_multiplier", "diamond_multiplier", "team_wallet",
	"combo_count", "combo_time", "last_delivery_player", "level_elapsed", "level_event_triggered",
	"level_event_time", "level_event_id", "event_value_multiplier", "event_pull_multiplier",
	"objective_progress", "objective_bonus_awarded", "goal_reached", "time_up_grace",
	"level_snapshot", "level_p1_start", "level_p2_start",
]
const QUICK_VARS: Array[String] = [
	"time_left", "run_money", "level_money", "p1_money", "p2_money", "p1_dynamite", "p2_dynamite",
	"combo_count", "combo_time", "goal_reached", "objective_progress", "level_elapsed", "team_wallet",
]
const MIRRORED: Dictionary = {
	"hud": ["show_overlay", "show_overlay_actions", "show_main_actions", "hide_overlay", "show_shop", "refresh_shop", "show_shop_message", "hide_shop", "show_level_celebration", "show_toast", "pulse_money", "play_goal_reached", "play_dynamite_used", "set_combo", "show_event_banner", "hide_event_banner", "update_status"],
	"feedback": ["play_catch", "play_delivery", "play_dynamite", "play_dynamite_throw", "play_combo", "play_level_event", "play_penalty"],
	"audio": ["play", "play_catch", "play_delivery"],
}
const SCREEN_ROOTS: Array[String] = ["show_overlay", "hide_overlay", "show_shop", "show_level_celebration"]
const SCREEN_DETAILS: Array[String] = ["show_overlay_actions", "show_main_actions", "refresh_shop", "show_shop_message"]

var controller: GoldMinerController
var link: DuoLink
## True once this device holds the mine both players are in.
var known: bool = false
var level_serial: int = 0
var next_item_id: int = 0
## The calls that draw the current full-screen panel, so it can be redrawn on
## a device that joins or reloads.
var screen_log: Array = []
var snapshot_clock: float = 0.0
var sent_state: int = -1
var predict_time: float = 0.0
var pending_cast: float = 0.0
var pending_angle: float = 0.0
var carried_targets: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if link == null:
		link = DuoLink.new()
		link.name = "DuoLink"
		add_child(link)
	link.started.connect(_on_started)
	link.left.connect(_on_left)
	link.mate_joined.connect(_on_mate_joined)
	link.mate_away.connect(_on_mate_away)
	link.received.connect(_on_received)

func is_online() -> bool:
	return link != null and link.active

func is_replica() -> bool:
	return is_online() and not link.is_host

## The replica never acts itself: it asks the host.  Returns true when the
## caller should stop because the request went out.
func ask(action: String, value: Variant = null) -> bool:
	if not is_replica():
		return false
	if not link.mate_here:
		link.open_lobby()
	else:
		link.send("do", [action, value])
	return true

## Nothing may run while the partner is missing.
func must_wait() -> bool:
	if not is_online() or link.mate_here:
		return false
	link.open_lobby()
	return true

func _process(delta: float) -> void:
	if not is_online() or not link.is_host:
		return
	if pending_cast > 0.0:
		pending_cast -= delta
		_try_cast()
	snapshot_clock -= delta
	if controller.state != sent_state:
		sent_state = controller.state
		snapshot_clock = 0.0
	if snapshot_clock <= 0.0 and known and link.mate_here:
		var is_playing: bool = controller.state == GoldMinerController.State.PLAYING
		snapshot_clock = SNAPSHOT_INTERVAL if is_playing else PAUSED_INTERVAL
		link.send_fast("s", make_snapshot())

# --- Mirroring -------------------------------------------------------------

func mirror(target: String, method: String, args: Array) -> void:
	if target == "hud":
		log_screen(method, args)
	if is_online() and link.is_host and known:
		link.send("fx", [target, method, args])

func log_screen(method: String, args: Array) -> void:
	if method in SCREEN_ROOTS:
		screen_log = [[method, args]]
	elif method in SCREEN_DETAILS:
		screen_log = screen_log.filter(func(entry: Array) -> bool: return entry[0] != method)
		screen_log.append([method, args])

func _apply_fx(data: Variant) -> void:
	if not data is Array or (data as Array).size() != 3:
		return
	var target: String = str(data[0])
	var method: String = str(data[1])
	if not MIRRORED.has(target) or not method in MIRRORED[target] or not data[2] is Array:
		return
	var args: Array = data[2]
	if target == "hud":
		log_screen(method, args)
		if method == "show_toast":
			controller.toast_time = 1.35
	controller.fx_target(target).callv(method, args)

# --- Whole state: start of a level, joining, reloading -----------------------

func level_started() -> void:
	level_serial += 1
	known = true
	send_full()

func send_full() -> void:
	if is_online() and link.is_host and known:
		link.send("full", export_state())

func export_state() -> Dictionary:
	var values: Dictionary = {}
	for key: String in FULL_VARS:
		values[key] = controller.get(key)
	var bought: Array = []
	for choice: int in controller.purchased_shop_choices:
		bought.append(choice)
	var items: Array = []
	for item: MineItem in controller.mine_items:
		if is_instance_valid(item):
			items.append(pack_item(item))
	return {
		"serial": level_serial, "next_id": next_item_id, "state": controller.state,
		"vars": values, "bought": bought, "items": items, "hooks": pack_hooks(),
		"screen": screen_log, "settings": controller.game_settings.to_dictionary(),
		"difficulty": controller.game_settings.difficulty_id,
	}

func import_state(data: Dictionary) -> void:
	level_serial = int(data["serial"])
	next_item_id = int(data["next_id"])
	controller.game_settings.apply_values(data["settings"])
	controller.game_settings.difficulty_id = str(data["difficulty"])
	controller.apply_settings_to_hooks()
	controller.clear_items()
	var values: Dictionary = data["vars"]
	for key: String in FULL_VARS:
		controller.set(key, values[key])
	controller.purchased_shop_choices.clear()
	for choice: int in data["bought"]:
		controller.purchased_shop_choices[choice] = true
	for packed: Array in data["items"]:
		unpack_item(packed)
	carried_targets.clear()
	predict_time = 0.0
	controller.backdrop.set_level(controller.current_level)
	controller.hud.hide_overlay()
	controller.hud.hide_shop()
	controller.hud.hide_level_celebration()
	controller.hud.hide_settings()
	screen_log = []
	for entry: Array in data["screen"]:
		if str(entry[0]) in SCREEN_ROOTS or str(entry[0]) in SCREEN_DETAILS:
			log_screen(str(entry[0]), entry[1])
			controller.hud.callv(str(entry[0]), entry[1])
	set_state(int(data["state"]))
	for hook_index: int in range(controller.hooks.size()):
		unpack_hook(hook_index, data["hooks"][hook_index], true)
	controller.refresh_event_glow()
	if controller.state != GoldMinerController.State.MENU:
		controller.update_hud()
	known = true

func pack_item(item: MineItem) -> Array:
	return [item.net_id, item.kind, item.home_position, item.value, item.weight, item.requires_team_lift, item.motion_kind, item.motion_amplitude, item.motion_speed, item.position]

func unpack_item(packed: Array) -> void:
	var spec: MineSpawnSpec = MineSpawnSpec.new(packed[1], packed[2], packed[3], packed[4], packed[5], packed[6], packed[7], packed[8])
	var item: MineItem = controller.add_item(spec)
	item.net_id = int(packed[0])
	item.idle_time = controller.level_elapsed
	item.position = packed[9]

func item_with_id(net_id: int) -> MineItem:
	for item: MineItem in controller.mine_items:
		if is_instance_valid(item) and item.net_id == net_id:
			return item
	return null

func item_added(item: MineItem) -> void:
	item.net_id = next_item_id
	next_item_id += 1

func item_spawned_late(item: MineItem) -> void:
	if is_online() and link.is_host:
		link.send("spawn", pack_item(item))

func item_removed(item: MineItem) -> void:
	if is_online() and link.is_host:
		link.send("gone", item.net_id)

# --- Snapshots ---------------------------------------------------------------

func pack_hooks() -> Array:
	var packed: Array = []
	for hook: MiningHook in controller.hooks:
		var carried: int = hook.carried_item.net_id if hook.carried_item != null and is_instance_valid(hook.carried_item) else -1
		packed.append([hook.state, snappedf(hook.swing_angle, 0.001), hook.swing_direction, hook.endpoint.snapped(Vector2(0.1, 0.1)), hook.shot_direction.snapped(Vector2(0.0001, 0.0001)), snappedf(hook.windup_time, 0.001), snappedf(hook.shot_time, 0.001), carried, hook.empty_return, snappedf(hook.miss_pose_time, 0.01), snappedf(hook.carry_weight_ratio, 0.01), hook.carry_team_pull])
	return packed

func make_snapshot() -> Array:
	var quick: Array = []
	for key: String in QUICK_VARS:
		var value: Variant = controller.get(key)
		quick.append(snappedf(value, 0.001) if value is float else value)
	var carried: Array = []
	for item: MineItem in controller.mine_items:
		if is_instance_valid(item) and not item.hook_owners.is_empty():
			carried.append([item.net_id, item.position.snapped(Vector2(0.1, 0.1)), snappedf(item.pull_intensity, 0.01)])
	return [level_serial, controller.state, quick, pack_hooks(), carried, controller.level_event_id]

func apply_snapshot(data: Variant) -> void:
	if not known or not data is Array or (data as Array).size() != 6 or int(data[0]) != level_serial:
		return
	for index: int in range(QUICK_VARS.size()):
		controller.set(QUICK_VARS[index], data[2][index])
	if str(data[5]) != controller.level_event_id:
		controller.level_event_id = str(data[5])
		controller.refresh_event_glow()
	carried_targets.clear()
	for entry: Array in data[4]:
		carried_targets[int(entry[0])] = entry[1]
		var item: MineItem = item_with_id(int(entry[0]))
		if item != null:
			item.pull_intensity = float(entry[2])
	for hook_index: int in range(controller.hooks.size()):
		unpack_hook(hook_index, data[3][hook_index], false)
	if int(data[1]) != controller.state:
		set_state(int(data[1]))
	for item: MineItem in controller.mine_items:
		if item.motion_kind != "static" and item.hook_owners.is_empty() and absf(item.idle_time - controller.level_elapsed) > 0.05:
			item.idle_time = controller.level_elapsed
	controller.update_hud()

## exact: take everything as it is (joining). Otherwise smooth small
## differences, because the snapshot is already a little old.
func unpack_hook(hook_index: int, packed: Array, exact: bool) -> void:
	var hook: MiningHook = controller.hooks[hook_index]
	var theirs: int = int(packed[0])
	var carried: MineItem = item_with_id(int(packed[7]))
	if not exact and hook_index == link.role and predict_time > 0.0:
		if theirs == MiningHook.State.SWINGING and hook.state != MiningHook.State.SWINGING:
			return
		if theirs != MiningHook.State.SWINGING:
			predict_time = 0.0
	if hook.carried_item != carried:
		if hook.carried_item != null and is_instance_valid(hook.carried_item):
			hook.carried_item.hook_owners.erase(hook)
			if hook.carried_item.hook_owners.is_empty():
				hook.carried_item.detach_all_hooks()
		hook.carried_item = null
		if carried != null:
			if not carried.hook_owners.has(hook):
				carried.hook_owners.append(hook)
				carried.play_catch_reaction()
			hook.attach_item(carried)
	var nearly_home: bool = (packed[3] as Vector2).distance_to(hook.rope_origin_world()) < 90.0
	if not exact and hook.state == MiningHook.State.SWINGING and theirs == MiningHook.State.RETRACTING and nearly_home:
		return
	var changed: bool = hook.state != theirs
	if changed and not exact and theirs == MiningHook.State.WINDUP:
		controller.audio_director.play("windup", -2.0)
	hook.state = theirs
	hook.swing_direction = float(packed[2])
	hook.shot_direction = packed[4]
	hook.empty_return = bool(packed[8])
	hook.miss_pose_time = float(packed[9])
	hook.carry_weight_ratio = float(packed[10])
	hook.carry_team_pull = bool(packed[11])
	if exact or changed:
		hook.windup_time = float(packed[5])
		hook.shot_time = float(packed[6])
	var angle: float = float(packed[1])
	hook.swing_angle = angle if exact or changed or absf(angle - hook.swing_angle) > 0.12 else lerpf(hook.swing_angle, angle, 0.3)
	if theirs != MiningHook.State.CARRYING:
		var endpoint: Vector2 = packed[3]
		hook.endpoint = endpoint if exact or hook.endpoint.distance_to(endpoint) > 130.0 else hook.endpoint.lerp(endpoint, 0.25)

func set_state(new_state: int) -> void:
	controller.state = new_state
	var is_playing: bool = new_state == GoldMinerController.State.PLAYING
	get_tree().paused = new_state == GoldMinerController.State.PAUSED
	controller.show_play_controls(is_playing)
	if is_replica():
		if new_state == GoldMinerController.State.MENU:
			controller.clear_items()
		# Each device keeps its own best score.
		match new_state:
			GoldMinerController.State.GAME_OVER: controller.update_records(controller.current_level)
			GoldMinerController.State.SHOP: controller.update_records(controller.current_level + 1)
			GoldMinerController.State.VICTORY: controller.update_records(MineLevelCatalog.LEVEL_COUNT)

## The replica's frame: same motion as the host, no rules.
func replica_process(delta: float) -> void:
	predict_time = maxf(0.0, predict_time - delta)
	controller.level_elapsed += delta
	controller.time_left = maxf(0.0, controller.time_left - delta)
	controller.combo_time = maxf(0.0, controller.combo_time - delta)
	for item: MineItem in controller.mine_items:
		if is_instance_valid(item) and carried_targets.has(item.net_id):
			item.position = item.position.lerp(carried_targets[item.net_id], 1.0 - exp(-20.0 * delta))
	for hook: MiningHook in controller.hooks:
		hook.tick(delta, GoldMinerController.MINE_RECT)
		if hook.state == MiningHook.State.CARRYING and hook.carried_item != null and is_instance_valid(hook.carried_item):
			hook.follow_item(hook.carried_item.position)
	controller.update_hud()
	controller.aim_guide.queue_redraw()

# --- What the players do -------------------------------------------------------

## Drop my own hook.  The replica shows it at once and tells the host the angle
## it saw, so aiming is right even when the connection is slow.
func cast_mine() -> void:
	var hook: MiningHook = controller.hooks[link.role]
	if link.is_host:
		hook.release_hook()
	elif hook.state == MiningHook.State.SWINGING and link.mate_here:
		link.send("do", ["cast", snappedf(hook.swing_angle, 0.0001)])
		predict_time = PREDICT_TIME
		hook.release_hook()

func _try_cast() -> void:
	var hook: MiningHook = controller.hooks[1 - link.role]
	if controller.state != GoldMinerController.State.PLAYING or controller.time_left <= 0.0 or hook.state != MiningHook.State.SWINGING:
		return
	pending_cast = 0.0
	if absf(pending_angle - hook.swing_angle) < 0.7:
		hook.swing_angle = clampf(pending_angle, MiningHook.MIN_ANGLE, MiningHook.MAX_ANGLE)
	hook.release_hook()
	# The partner pressed a moment ago: catch up inside the wind-up.
	hook.windup_time = maxf(0.02, hook.windup_time - link.lag_seconds())

func _do(action: String, value: Variant) -> void:
	match action:
		"cast":
			pending_cast = 0.3
			pending_angle = float(value)
			_try_cast()
		"dynamite": controller.use_dynamite(1 - link.role)
		"pause": controller.pause_game()
		"resume": controller.resume_game()
		"start": controller.start_new_game()
		"retry": controller.retry_level()
		"menu": controller.return_to_menu()
		"buy": controller.purchase_shop_item(int(value))
		"next": controller.continue_to_next_level()
		"difficulty": controller.select_difficulty(str(value))

# --- Connection ----------------------------------------------------------------

func _on_started(_role: int, fresh: bool, is_host: bool) -> void:
	known = false
	controller.show_role_hint()
	if is_host and fresh:
		known = true
		controller.start_new_game()
	elif not is_host:
		get_tree().paused = false

func _on_mate_joined(fresh: bool) -> void:
	if link.is_host:
		if known:
			send_full()
	elif fresh:
		# The host reloaded: give the mine back.
		link.send("back", export_state() if known else null)

func _on_mate_away() -> void:
	if link.is_host:
		if controller.state == GoldMinerController.State.PLAYING:
			controller.pause_game()
	elif controller.state == GoldMinerController.State.PLAYING:
		get_tree().paused = true
		controller.state = GoldMinerController.State.PAUSED
		controller.show_play_controls(false)

func _on_left() -> void:
	known = false
	get_tree().paused = false
	controller.game_settings.load_from_disk()
	controller.apply_settings_to_hooks()
	controller.apply_audio_settings()
	controller.show_role_hint()
	controller.return_to_menu()

func _on_received(kind: String, data: Variant) -> void:
	if link.is_host:
		if kind == "do" and data is Array and (data as Array).size() == 2 and known:
			_do(str(data[0]), data[1])
		elif kind == "back" and not known:
			if data is Dictionary:
				import_state(data)
				level_serial += 1
				controller.resume_after_restore()
			else:
				known = true
				controller.return_to_menu()
			send_full()
		return
	match kind:
		"s": apply_snapshot(data)
		"fx": _apply_fx(data)
		"full":
			if data is Dictionary:
				import_state(data)
		"spawn":
			if data is Array:
				unpack_item(data)
				controller.refresh_event_glow()
		"gone":
			var item: MineItem = item_with_id(int(data))
			if item != null:
				for hook: MiningHook in controller.hooks:
					if hook.carried_item == item:
						hook.carried_item = null
				item.detach_all_hooks()
				controller.mine_items.erase(item)
				item.queue_free()
