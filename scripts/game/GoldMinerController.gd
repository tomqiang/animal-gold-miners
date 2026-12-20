class_name GoldMinerController
extends Node2D
## Composition root for the independent co-op game.  Hook motion, items, HUD,
## and level data are intentionally separated so later modes can reuse them.

const MineBackdropScript: Script = preload("res://scripts/visual/MineBackdrop.gd")
const MineItemScript: Script = preload("res://scripts/game/MineItem.gd")
const MiningHookScript: Script = preload("res://scripts/game/MiningHook.gd")
const MiningHudScript: Script = preload("res://scripts/ui/MiningHud.gd")
const MiningFeedbackDirectorScript: Script = preload("res://scripts/visual/MiningFeedbackDirector.gd")
const MiningAudioDirectorScript: Script = preload("res://scripts/audio/MiningAudioDirector.gd")
const GoldMinerSettingsScript: Script = preload("res://data/GoldMinerSettings.gd")
const MineShopCatalogScript: Script = preload("res://data/MineShopCatalog.gd")
const MineEventCatalogScript: Script = preload("res://data/MineEventCatalog.gd")
const MineSpawnSpecScript: Script = preload("res://data/MineSpawnSpec.gd")
const GoldMinerDifficultyScript: Script = preload("res://data/GoldMinerDifficulty.gd")

enum State { MENU, SETTINGS, PLAYING, CELEBRATION, SHOP, GAME_OVER, VICTORY }

const MINE_RECT: Rect2 = Rect2(150, 242, 1620, 738)
const TEAM_LIFT_POINT: Vector2 = Vector2(960, 238)

var backdrop: MineBackdrop
var hud: MiningHud
var feedback_director: Node2D
var audio_director: Node
var game_settings: Variant
var hooks: Array[MiningHook] = []
var mine_items: Array[MineItem] = []
var state: int = State.MENU
var current_level: int = 0
# Current mine income resets at the start of every level.
var level_money: int = 0
# Campaign score never decreases and is used for cumulative level targets.
var run_money: int = 0
var level_start_money: int = 0
var p1_money: int = 0
var p2_money: int = 0
var time_left: float = 0.0
var p1_dynamite: int = 2
var p2_dynamite: int = 2
var pull_multiplier: float = 1.0
var diamond_multiplier: float = 1.0
# Spendable shop balance. Income credits both run_money and team_wallet, while
# purchases debit only this wallet so buying supplies cannot erase progress.
var team_wallet: int = 0
var purchased_shop_choices: Dictionary[int, bool] = {}
var toast_time: float = 0.0
var combo_count: int = 0
var combo_time: float = 0.0
var last_delivery_player: int = 0
var level_elapsed: float = 0.0
var level_event_triggered: bool = false
var level_event_time: float = 0.0
var level_event_id: String = ""
var event_value_multiplier: float = 1.0
var event_pull_multiplier: float = 1.0
var objective_progress: int = 0
var objective_bonus_awarded: bool = false
var goal_reached: bool = false

const COMBO_WINDOW: float = 4.2

func _ready() -> void:
	game_settings = GoldMinerSettingsScript.new()
	game_settings.load_from_disk()
	backdrop = MineBackdropScript.new() as MineBackdrop
	add_child(backdrop)
	feedback_director = MiningFeedbackDirectorScript.new() as Node2D
	add_child(feedback_director)
	feedback_director.connect("dynamite_exploded", Callable(self, "_on_dynamite_exploded"))
	audio_director = MiningAudioDirectorScript.new() as Node
	add_child(audio_director)
	hud = MiningHudScript.new() as MiningHud
	add_child(hud)
	hud.exit_requested.connect(return_to_menu)
	hud.shop_choice_selected.connect(purchase_shop_item)
	hud.shop_continue_requested.connect(continue_to_next_level)
	hud.level_celebration_finished.connect(_on_level_celebration_finished)
	hud.start_requested.connect(start_new_game)
	hud.settings_requested.connect(open_settings)
	hud.settings_applied.connect(apply_game_settings)
	hud.settings_cancelled.connect(cancel_settings)
	hud.difficulty_selected.connect(select_difficulty)
	create_hooks()
	apply_settings_to_hooks()
	apply_audio_settings()
	apply_display_settings()
	show_menu()

func create_hooks() -> void:
	var yier_hook: MiningHook = MiningHookScript.new() as MiningHook
	add_child(yier_hook)
	yier_hook.configure(1, Vector2(680, 184), "一二", Color("f8f2e3"))
	yier_hook.set_world_miner_visible(false)
	yier_hook.launch_started.connect(_on_hook_windup)
	yier_hook.launch_released.connect(_on_hook_launch)
	yier_hook.empty_returned.connect(_on_empty_hook_returned)
	hooks.append(yier_hook)
	var bubu_hook: MiningHook = MiningHookScript.new() as MiningHook
	add_child(bubu_hook)
	bubu_hook.configure(2, Vector2(1122, 184), "布布", Color("c9825d"))
	bubu_hook.set_world_miner_visible(false)
	bubu_hook.launch_started.connect(_on_hook_windup)
	bubu_hook.launch_released.connect(_on_hook_launch)
	bubu_hook.empty_returned.connect(_on_empty_hook_returned)
	# Offset the two swings so local partners naturally cover different lanes.
	bubu_hook.swing_angle = 2.08
	bubu_hook.swing_direction = -1.0
	hooks.append(bubu_hook)

func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time = maxf(0.0, toast_time - delta)
		if toast_time <= 0.0:
			hud.show_toast("")
	if state != State.PLAYING:
		return
	level_elapsed += delta
	update_combo(delta)
	update_level_event(delta)
	time_left = maxf(0.0, time_left - delta)
	for hook in hooks:
		hook.tick(delta, MINE_RECT)
	check_hook_collisions()
	update_carried_items(delta)
	update_hud()
	if time_left <= 0.0:
		resolve_level(run_money >= current_goal())

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_F11:
		toggle_fullscreen()
		return
	if state == State.MENU or state == State.GAME_OVER or state == State.VICTORY:
		if key_event.keycode == KEY_ENTER or key_event.keycode == KEY_SPACE:
			start_new_game()
		elif state == State.MENU and key_event.keycode == KEY_C:
			open_settings()
		return
	if state == State.SETTINGS:
		if key_event.keycode == KEY_ESCAPE:
			cancel_settings()
		return
	if state == State.SHOP:
		if key_event.keycode == KEY_1:
			purchase_shop_item(1)
		elif key_event.keycode == KEY_2:
			purchase_shop_item(2)
		elif key_event.keycode == KEY_3:
			purchase_shop_item(3)
		elif key_event.keycode == KEY_ENTER or key_event.keycode == KEY_SPACE:
			continue_to_next_level()
		return
	if key_event.physical_keycode == KEY_S:
		hooks[0].release_hook()
	elif key_event.keycode == KEY_DOWN:
		hooks[1].release_hook()
	elif key_event.physical_keycode == KEY_W:
		use_dynamite(0)
	elif key_event.keycode == KEY_UP:
		use_dynamite(1)

func start_new_game() -> void:
	current_level = 0
	p1_dynamite = game_settings.initial_dynamite
	p2_dynamite = game_settings.initial_dynamite
	pull_multiplier = 1.0
	diamond_multiplier = 1.0
	team_wallet = 0
	run_money = 0
	p1_money = 0
	p2_money = 0
	purchased_shop_choices.clear()
	reset_combo()
	hud.hide_settings()
	spawn_level()

func spawn_level() -> void:
	clear_items()
	backdrop.set_level(current_level)
	level_start_money = run_money
	level_money = 0
	time_left = configured_level_time(current_level)
	level_elapsed = 0.0
	level_event_triggered = false
	level_event_time = 0.0
	level_event_id = ""
	event_value_multiplier = 1.0
	event_pull_multiplier = 1.0
	objective_progress = 0
	objective_bonus_awarded = false
	goal_reached = run_money >= current_goal()
	reset_combo()
	for spec in MineLevelCatalog.spawns(current_level):
		var item: MineItem = MineItemScript.new() as MineItem
		add_child(item)
		item.configure(spec)
		mine_items.append(item)
	for hook in hooks:
		hook.begin_retract()
	state = State.PLAYING
	hud.hide_overlay()
	if goal_reached:
		show_toast("此前的超额收入已覆盖本关累计目标 · 继续淘金为后续关卡储备")
	else:
		show_toast(MineLevelCatalog.intro_tip(current_level))
	update_hud()

func clear_items() -> void:
	for item in mine_items:
		if is_instance_valid(item):
			item.detach_all_hooks()
			item.queue_free()
	mine_items.clear()

func check_hook_collisions() -> void:
	for hook in hooks:
		if hook.state != MiningHook.State.SHOOTING:
			continue
		apply_hook_aim_assist(hook)
		for item in mine_items:
			if not is_instance_valid(item):
				continue
			var intersects_item: bool = hook.distance_to_shot_path(item.position) <= item.radius + 15.0
			if item.is_hazard() and intersects_item:
				trigger_hazard(item, hook)
				break
			if not item.can_attach(hook):
				continue
			if intersects_item and item.attach_hook(hook):
				hook.attach_item(item)
				feedback_director.play_catch(item.position, item.kind)
				audio_director.play_catch(item.kind)
				if item.requires_team_lift and item.hook_owners.size() == 1:
					show_toast("巨型黄金太重了！另一位矿工快来帮忙牵引。")
				break

func trigger_hazard(item: MineItem, hook: MiningHook) -> void:
	if state != State.PLAYING or not is_instance_valid(item) or not item.is_hazard():
		return
	var penalty: float = MineLevelCatalog.hazard_penalty(current_level) * GoldMinerDifficultyScript.miss_multiplier(game_settings.difficulty_id)
	time_left = maxf(0.0, time_left - penalty)
	hook.react_to_hazard()
	feedback_director.play_dynamite(item.position)
	feedback_director.play_penalty(item.position + Vector2(0.0, -58.0), penalty)
	audio_director.play("dynamite", 0.5)
	show_toast("碰到危险炸弹！强制回钩 · -%.1f 秒" % penalty)
	mine_items.erase(item)
	item.queue_free()

func apply_hook_aim_assist(hook: MiningHook) -> void:
	var best_target: MineItem
	var best_edge_distance: float = 9999.0
	var assist_multiplier: float = GoldMinerDifficultyScript.assist_multiplier(game_settings.difficulty_id)
	var assist_range: float = 34.0 * assist_multiplier
	for item in mine_items:
		if not is_instance_valid(item) or not item.can_attach(hook):
			continue
		var to_item: Vector2 = item.position - hook.endpoint
		var edge_distance: float = to_item.length() - item.radius
		var forward_distance: float = hook.shot_direction.dot(to_item)
		if edge_distance >= 0.0 and edge_distance <= assist_range and forward_distance >= -14.0 and edge_distance < best_edge_distance:
			best_target = item
			best_edge_distance = edge_distance
	if best_target != null:
		hook.apply_magnetic_assist(best_target.position, assist_multiplier)

func update_carried_items(delta: float) -> void:
	var delivered_items: Array[MineItem] = []
	for item in mine_items:
		if not is_instance_valid(item) or item.hook_owners.is_empty():
			continue
		var active_owners: Array[MiningHook] = []
		for owner in item.hook_owners:
			if is_instance_valid(owner) and owner.carried_item == item:
				active_owners.append(owner)
		if active_owners.is_empty():
			item.detach_all_hooks()
			continue
		var target: Vector2 = active_owners[0].rope_origin_world()
		var pull_speed: float = pull_speed_for_item(item, active_owners.size() >= 2)
		if item.requires_team_lift and active_owners.size() >= 2:
			target = TEAM_LIFT_POINT
		var team_pull_active: bool = active_owners.size() >= 2
		for owner in active_owners:
			owner.set_pull_feedback(item.weight, team_pull_active)
		item.set_pull_feedback(pull_speed)
		if not item.is_catch_locked():
			item.position = item.position.move_toward(target, pull_speed * delta)
		for owner in active_owners:
			owner.follow_item(item.position)
		if item.position.distance_to(target) < 9.0:
			delivered_items.append(item)
	for item in delivered_items:
		if state != State.PLAYING:
			break
		deliver_item(item)

func deliver_item(item: MineItem) -> void:
	if state != State.PLAYING or not is_instance_valid(item):
		return
	var owner_id: int = delivery_owner_id(item)
	var final_value: int = item.value
	if item.kind == "bag":
		final_value = int([120, 280, 460, 620].pick_random())
	if item.kind == "gem" or item.kind == "diamond_pig" or item.kind == "bag":
		final_value = int(round(float(final_value) * diamond_multiplier))
	var depth_bonus: int = depth_bonus_for_item(item, final_value)
	final_value += depth_bonus
	if is_item_boosted_by_event(item):
		final_value = int(round(float(final_value) * event_value_multiplier))
	var combo_bonus: int = update_delivery_combo(owner_id, final_value)
	final_value += combo_bonus
	var challenge_reward: int = advance_objective_for_item(item, owner_id)
	level_money += final_value
	run_money += final_value
	team_wallet += final_value
	award_player_money(item, final_value)
	var team_lift_bonus: String = " · 双人牵引！" if item.requires_team_lift and item.hook_owners.size() >= 2 else ""
	var combo_text: String = " · 连携奖励 +$%d" % combo_bonus if combo_bonus > 0 else ""
	var depth_text: String = " · 深层 +$%d" % depth_bonus if depth_bonus > 0 else ""
	var challenge_text: String = " · 挑战奖励 +$%d" % challenge_reward if challenge_reward > 0 else ""
	show_toast("收获 $%d%s%s%s%s" % [final_value, team_lift_bonus, combo_text, depth_text, challenge_text])
	feedback_director.play_delivery(item.position, final_value, combo_bonus)
	if combo_count >= 2:
		feedback_director.play_combo(item.position, combo_count)
	audio_director.play_delivery(item.kind, combo_count)
	hud.pulse_money(final_value)
	for owner in item.hook_owners:
		if is_instance_valid(owner):
			owner.finish_delivery()
	item.detach_all_hooks()
	mine_items.erase(item)
	item.queue_free()
	check_goal_reached()

func check_goal_reached() -> void:
	if goal_reached or run_money < current_goal():
		return
	goal_reached = true
	show_toast("累计目标已达成！剩余 %.0f 秒继续淘金，为下一关提前储备。" % ceili(time_left))
	feedback_director.play_level_event("达标！继续淘金！", Vector2(960.0, 410.0))
	audio_director.play("event", -1.0)
	hud.play_goal_reached()

func award_player_money(item: MineItem, amount: int) -> void:
	var owners: Array[MiningHook] = []
	for owner in item.hook_owners:
		if is_instance_valid(owner):
			owners.append(owner)
	if owners.size() >= 2:
		var p1_share: int = int(ceili(float(amount) * 0.5))
		p1_money += p1_share
		p2_money += amount - p1_share
		return
	if owners.size() == 1:
		if owners[0].player_id == 1:
			p1_money += amount
		else:
			p2_money += amount

func use_dynamite(hook_index: int) -> void:
	if state != State.PLAYING or hook_index < 0 or hook_index >= hooks.size():
		return
	var hook: MiningHook = hooks[hook_index]
	var available: int = p1_dynamite if hook_index == 0 else p2_dynamite
	if available <= 0 or hook.carried_item == null:
		return
	if hook_index == 0:
		p1_dynamite -= 1
	else:
		p2_dynamite -= 1
	var item: MineItem = hook.carried_item
	show_toast("砰！丢弃了 %s，钩子快速收回。" % item_name(item.kind))
	hud.play_dynamite_used(hook_index)
	hook.play_dynamite_reaction()
	feedback_director.call("play_dynamite_throw", hook.rope_origin_world() + Vector2(0.0, -32.0), item.position)
	audio_director.play("dynamite_throw", -1.0)
	for owner in item.hook_owners:
		if is_instance_valid(owner):
			owner.begin_retract()
	item.detach_all_hooks()
	mine_items.erase(item)
	item.queue_free()
	update_hud()

func _on_dynamite_exploded(_world_position: Vector2) -> void:
	audio_director.play("dynamite", 0.0)

func resolve_level(success: bool) -> void:
	if state != State.PLAYING:
		return
	end_level_event()
	reset_combo()
	for item in mine_items:
		if is_instance_valid(item):
			item.detach_all_hooks()
	for hook in hooks:
		hook.begin_retract()
	if not success:
		state = State.GAME_OVER
		audio_director.play("miss", -1.0)
		hud.show_overlay("时间到，累计目标差一点！", "累计收入 $%d / 累计目标 $%d。\n本关新收入 $%d，还差 $%d。\n%s" % [run_money, current_goal(), level_money, maxi(0, current_goal() - run_money), MineLevelCatalog.objective_text(current_level, objective_progress)], "按 Enter / Space 从第一关重新开始")
		return
	state = State.CELEBRATION
	audio_director.play("clear", 0.5)
	hud.show_level_celebration(current_level + 1, level_money, current_goal(), run_money, level_start_money)

func _on_level_celebration_finished() -> void:
	if state != State.CELEBRATION:
		return
	if current_level >= MineLevelCatalog.LEVEL_COUNT - 1:
		state = State.VICTORY
		hud.show_overlay("黄金矿洞大丰收！", "一二和布布完成了七座矿洞的团队挑战。\n最终关收入：$%d\n七关累计收入：$%d" % [level_money, run_money], "按 Enter / Space 再玩一次")
		return
	state = State.SHOP
	purchased_shop_choices.clear()
	hud.show_shop(team_wallet, run_money, level_money, current_goal(), int(ceili(time_left)))

func purchase_shop_item(choice: int) -> void:
	if state != State.SHOP or choice < 1 or choice > MineShopCatalogScript.CHOICE_COUNT:
		return
	if bool(purchased_shop_choices.get(choice, false)):
		return
	var price: int = MineShopCatalogScript.price(choice)
	if team_wallet < price:
		hud.show_shop_message("金币不够，这件补给需要 $%d。可以换一件，或直接进入下一关。" % price)
		hud.refresh_shop(team_wallet, purchased_shop_choices)
		return
	team_wallet -= price
	audio_director.play("coin", -2.0)
	purchased_shop_choices[choice] = true
	var effect_message: String = ""
	match choice:
		1:
			pull_multiplier += 0.25
			effect_message = "大力卷轴已装入绳轮：后续物品拉取速度提升 25%！"
		2:
			p1_dynamite += 1
			p2_dynamite += 1
			effect_message = "炸药补给已装车：一二和布布各获得 1 根炸药。"
		3:
			diamond_multiplier += 0.35
			effect_message = "幸运灯已经点亮：后续钻石、福袋和叼钻石小猪价值提升 35%。"
	hud.show_shop_message("购买成功 · 花费 $%d · 剩余可用金币 $%d\n%s" % [price, team_wallet, effect_message])
	hud.refresh_shop(team_wallet, purchased_shop_choices)

func continue_to_next_level() -> void:
	if state != State.SHOP:
		return
	hud.hide_shop()
	current_level += 1
	spawn_level()

func pull_speed_for_item(item: MineItem, team_lift_active: bool) -> float:
	# Weight classes are intentionally legible: fast gems, deliberate gold,
	# and slow rocks.  Dynamite therefore has a meaningful rescue use.
	var base_speed: float = 420.0
	match item.kind:
		"gem": base_speed = 740.0
		"mole", "bag": base_speed = 660.0
		"diamond_pig": base_speed = 610.0
		"gold_small": base_speed = 470.0
		"gold_medium": base_speed = 280.0
		"gold_large": base_speed = 150.0
		"giant_gold": base_speed = 220.0 if team_lift_active else 84.0
		"rock": base_speed = 100.0
	var reference_weight: float = reference_weight_for_kind(item.kind)
	var weight_modifier: float = clampf(reference_weight / maxf(item.weight, 0.05), 0.75, 1.25)
	var event_modifier: float = event_pull_multiplier if is_item_heavy(item) else 1.0
	return base_speed * weight_modifier * pull_multiplier * game_settings.item_pull_multiplier * event_modifier

func reference_weight_for_kind(kind: String) -> float:
	match kind:
		"gem": return 0.52
		"mole": return 0.72
		"diamond_pig": return 0.74
		"bag": return 1.10
		"gold_small": return 1.0
		"gold_medium": return 2.35
		"gold_large": return 4.50
		"giant_gold": return 8.60
		"rock": return 3.80
		_: return 1.0

func delivery_owner_id(item: MineItem) -> int:
	var valid_owners: Array[MiningHook] = []
	for owner in item.hook_owners:
		if is_instance_valid(owner):
			valid_owners.append(owner)
	if valid_owners.size() >= 2:
		return 3
	if valid_owners.size() == 1:
		return valid_owners[0].player_id
	return 0

func update_delivery_combo(owner_id: int, base_value: int) -> int:
	if owner_id == 0:
		reset_combo()
		return 0
	if owner_id == 3:
		combo_count = maxi(2, combo_count + 1)
		last_delivery_player = 0
	elif combo_time > 0.0 and last_delivery_player != 0 and last_delivery_player != owner_id:
		combo_count += 1
		last_delivery_player = owner_id
	else:
		combo_count = 1
		last_delivery_player = owner_id
	combo_time = COMBO_WINDOW
	if combo_count < 2:
		return 0
	var combo_rate: float = minf(0.08 * float(combo_count - 1), 0.40)
	return int(round(float(base_value) * combo_rate))

func update_combo(delta: float) -> void:
	if combo_time <= 0.0:
		return
	combo_time = maxf(0.0, combo_time - delta)
	if combo_time <= 0.0:
		reset_combo()

func reset_combo() -> void:
	combo_count = 0
	combo_time = 0.0
	last_delivery_player = 0
	if hud != null:
		hud.set_combo(0, 0.0)

func update_level_event(delta: float) -> void:
	if not level_event_triggered:
		var event_data: Dictionary = MineEventCatalogScript.event_for_level(current_level)
		var trigger_elapsed: float = float(event_data.get("trigger_elapsed", 9999.0))
		if level_elapsed >= trigger_elapsed:
			start_level_event(event_data)
	if level_event_time > 0.0:
		level_event_time = maxf(0.0, level_event_time - delta)
		if level_event_time <= 0.0:
			end_level_event()

func start_level_event(event_data: Dictionary) -> void:
	level_event_triggered = true
	level_event_id = String(event_data.get("id", ""))
	level_event_time = float(event_data.get("duration", 10.0))
	event_value_multiplier = 1.0
	event_pull_multiplier = 1.0
	match level_event_id:
		"gold_rush":
			event_value_multiplier = 1.25
		"crystal_rain":
			event_value_multiplier = 1.25
			spawn_bonus_crystals()
		"moonlight_lift":
			event_pull_multiplier = 1.55
	for item in mine_items:
		if is_instance_valid(item):
			item.set_event_active(is_item_boosted_by_event(item))
	var title: String = String(event_data.get("title", "矿洞事件"))
	var body: String = String(event_data.get("body", ""))
	hud.show_event_banner(title, body, level_event_time)
	feedback_director.play_level_event(title, Vector2(960.0, 410.0))
	audio_director.play("event", 0.5)

func end_level_event() -> void:
	event_value_multiplier = 1.0
	event_pull_multiplier = 1.0
	level_event_id = ""
	for item in mine_items:
		if is_instance_valid(item):
			item.set_event_active(false)
	hud.hide_event_banner()

func spawn_bonus_crystals() -> void:
	var candidate_positions: Array[Vector2] = [
		Vector2(760.0, 590.0), Vector2(1160.0, 580.0),
		Vector2(900.0, 540.0), Vector2(1320.0, 620.0),
		Vector2(610.0, 620.0), Vector2(1030.0, 690.0),
		Vector2(1460.0, 570.0), Vector2(840.0, 820.0),
	]
	var spawned_count: int = 0
	for bonus_position: Vector2 in candidate_positions:
		var position_is_clear: bool = true
		for existing_item in mine_items:
			if is_instance_valid(existing_item) and existing_item.position.distance_to(bonus_position) < existing_item.radius + 58.0:
				position_is_clear = false
				break
		if not position_is_clear:
			continue
		var spec: Variant = MineSpawnSpecScript.new("gem", bonus_position, 480, 0.48)
		var item: MineItem = MineItemScript.new() as MineItem
		add_child(item)
		item.configure(spec)
		item.set_event_active(true)
		mine_items.append(item)
		spawned_count += 1
		if spawned_count >= 2:
			break

func is_item_boosted_by_event(item: MineItem) -> bool:
	match level_event_id:
		"gold_rush":
			return item.kind.begins_with("gold") or item.kind == "giant_gold"
		"crystal_rain":
			return item.kind == "gem" or item.kind == "diamond_pig"
		"moonlight_lift":
			return is_item_heavy(item)
		_:
			return false

func is_item_heavy(item: MineItem) -> bool:
	return item.weight >= 3.5 or item.kind == "giant_gold" or item.kind == "rock"

func advance_objective_for_item(item: MineItem, owner_id: int) -> int:
	if objective_bonus_awarded:
		return 0
	var qualifies: bool = false
	match MineLevelCatalog.objective_type(current_level):
		"gem":
			qualifies = item.kind == "gem" or item.kind == "diamond_pig"
		"moving":
			qualifies = item.is_moving_target()
		"team_lift":
			qualifies = item.requires_team_lift and owner_id == 3
	if not qualifies:
		return 0
	var target: int = MineLevelCatalog.objective_target(current_level)
	objective_progress = mini(objective_progress + 1, target)
	if objective_progress >= target:
		objective_bonus_awarded = true
		var reward: int = MineLevelCatalog.objective_reward(current_level)
		level_money += reward
		run_money += reward
		team_wallet += reward
		var p1_share: int = int(ceili(float(reward) * 0.5))
		p1_money += p1_share
		p2_money += reward - p1_share
		feedback_director.play_level_event("任务完成！", Vector2(960.0, 470.0))
		audio_director.play("event", -1.0)
		return reward
	return 0

func objective_is_complete() -> bool:
	return objective_progress >= MineLevelCatalog.objective_target(current_level)

func depth_bonus_for_item(item: MineItem, base_value: int) -> int:
	if item.kind == "rock" or base_value <= 0:
		return 0
	var depth_progress: float = clampf((item.home_position.y - 360.0) / 500.0, 0.0, 1.0)
	var depth_rate: float = depth_progress * 0.22
	return int(round(float(base_value) * depth_rate))

func _on_hook_windup(_player_id: int) -> void:
	audio_director.play("windup", -2.0)

func _on_hook_launch(_player_id: int) -> void:
	audio_director.play("launch", -1.0)

func _on_empty_hook_returned(_player_id: int) -> void:
	audio_director.play("miss", -3.0)
	if state != State.PLAYING:
		return
	var penalty: float = MineLevelCatalog.miss_penalty(current_level) * GoldMinerDifficultyScript.miss_multiplier(game_settings.difficulty_id)
	time_left = maxf(0.0, time_left - penalty)
	show_toast("空钩 -%.1f 秒 · 看准轨迹再放钩" % penalty)
	feedback_director.play_penalty(Vector2(960.0, 360.0), penalty)

func update_hud() -> void:
	hud.update_status(MineLevelCatalog.level_name(current_level), current_level + 1, run_money, level_money, current_goal(), int(ceili(time_left)), p1_dynamite, p2_dynamite, p1_money, p2_money, combo_count, combo_time, goal_reached, MineLevelCatalog.objective_text(current_level, objective_progress), GoldMinerDifficultyScript.display_name(game_settings.difficulty_id))
	for hook_index: int in range(hooks.size()):
		var hook: MiningHook = hooks[hook_index]
		hud.update_player_pose(hook_index, hook.texture_for_current_state(), hook.state)

func current_goal() -> int:
	var difficulty_multiplier: float = GoldMinerDifficultyScript.goal_multiplier(game_settings.difficulty_id)
	return maxi(1, int(round(float(MineLevelCatalog.level_goal(current_level)) * game_settings.goal_multiplier * difficulty_multiplier)))

func configured_level_time(level_index: int) -> float:
	var difficulty_multiplier: float = GoldMinerDifficultyScript.time_multiplier(game_settings.difficulty_id)
	return MineLevelCatalog.level_time(level_index) * game_settings.level_time_multiplier * difficulty_multiplier

func show_menu() -> void:
	state = State.MENU
	backdrop.set_level(0)
	hud.hide_shop()
	hud.hide_settings()
	hud.update_status(MineLevelCatalog.level_name(0), 1, 0, 0, current_goal(), int(round(configured_level_time(0))), game_settings.initial_dynamite, game_settings.initial_dynamite, 0, 0, 0, 0.0, false, "", GoldMinerDifficultyScript.display_name(game_settings.difficulty_id))
	hud.show_overlay("一二布布：黄金矿洞", "每关 45 秒；目标按七关累计收入计算，以前关卡赚到的钱始终有效。\n提前达标不会停表，超额收入会直接降低后续关卡压力。\n当前难度：%s" % GoldMinerDifficultyScript.display_name(game_settings.difficulty_id), "选择难度后按 Enter / Space 开始")
	hud.show_main_actions(game_settings.difficulty_id)

func select_difficulty(difficulty_id: String) -> void:
	if state != State.MENU:
		return
	game_settings.difficulty_id = GoldMinerDifficultyScript.normalize(difficulty_id)
	var save_status: Error = game_settings.save_to_disk()
	show_menu()
	if save_status != OK:
		show_toast("难度已在本次游戏生效，但无法保存到本机。")

func return_to_menu() -> void:
	clear_items()
	for hook in hooks:
		hook.begin_retract()
	current_level = 0
	p1_dynamite = game_settings.initial_dynamite
	p2_dynamite = game_settings.initial_dynamite
	pull_multiplier = 1.0
	diamond_multiplier = 1.0
	team_wallet = 0
	run_money = 0
	level_money = 0
	purchased_shop_choices.clear()
	p1_money = 0
	p2_money = 0
	reset_combo()
	end_level_event()
	show_menu()

func toggle_fullscreen() -> void:
	var is_fullscreen: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	game_settings.fullscreen = not is_fullscreen
	apply_display_settings()
	var save_status: Error = game_settings.save_to_disk()
	if save_status != OK:
		show_toast("显示设置已应用，但无法保存到本机。")

func open_settings() -> void:
	if state != State.MENU:
		return
	state = State.SETTINGS
	hud.show_settings(game_settings.to_dictionary(), GoldMinerSettingsScript.default_dictionary())

func apply_game_settings(values: Dictionary) -> void:
	if state != State.SETTINGS:
		return
	game_settings.apply_values(values)
	var save_status: Error = game_settings.save_to_disk()
	apply_settings_to_hooks()
	apply_audio_settings()
	apply_display_settings()
	show_menu()
	if save_status != OK:
		show_toast("设置已在本次游戏生效，但无法保存到本机。")

func cancel_settings() -> void:
	if state != State.SETTINGS:
		return
	show_menu()

func apply_settings_to_hooks() -> void:
	for hook in hooks:
		hook.configure_motion(game_settings.swing_speed, game_settings.shoot_speed, game_settings.empty_retract_speed, game_settings.windup_duration)

func apply_audio_settings() -> void:
	if audio_director != null:
		audio_director.set_volume_linear(game_settings.sound_volume)

func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var desired_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if game_settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(desired_mode)
	if not game_settings.fullscreen:
		var window_size: Vector2i = Vector2i(1600, 900)
		var screen_size: Vector2i = DisplayServer.screen_get_size()
		DisplayServer.window_set_size(window_size)
		DisplayServer.window_set_position((screen_size - window_size) / 2)

func item_name(kind: String) -> String:
	match kind:
		"rock": return "大石头"
		"gold_small": return "小金块"
		"gold_medium": return "中金块"
		"gold_large": return "大金块"
		"giant_gold": return "巨型黄金"
		"gem": return "晶钻"
		"bag": return "矿洞商人"
		"mole": return "移动小猪"
		"diamond_pig": return "叼钻石小猪"
		"hazard_bomb": return "危险炸弹"
		_: return "矿物"

func show_toast(message: String) -> void:
	hud.show_toast(message)
	toast_time = 1.35
