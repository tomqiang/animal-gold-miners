extends SceneTree
## Headless smoke test for the independent mine project.  Run with:
## godot --headless --path . -s res://tests/GoldMinerSmoke.gd

const ControllerScript: Script = preload("res://scripts/game/GoldMinerController.gd")
const SettingsScript: Script = preload("res://data/GoldMinerSettings.gd")
const EventCatalogScript: Script = preload("res://data/MineEventCatalog.gd")
const DifficultyScript: Script = preload("res://data/GoldMinerDifficulty.gd")

func _init() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var validation_settings: Variant = SettingsScript.new()
	validation_settings.apply_values({"shoot_speed": 99999.0, "initial_dynamite": -5, "sound_volume": 3.0, "difficulty_id": "unknown"})
	assert(is_equal_approx(validation_settings.shoot_speed, 900.0))
	assert(validation_settings.initial_dynamite == 0)
	assert(is_equal_approx(validation_settings.sound_volume, 1.0))
	assert(validation_settings.difficulty_id == "easy")
	assert(DifficultyScript.goal_multiplier("extreme") > DifficultyScript.goal_multiplier("hard"))
	assert(DifficultyScript.time_multiplier("extreme") < DifficultyScript.time_multiplier("hard"))
	var migration_settings: Variant = SettingsScript.new()
	migration_settings.apply_values({"swing_speed": 0.86, "shoot_speed": 760.0, "empty_retract_speed": 820.0, "windup_duration": 0.14})
	migration_settings.migrate_legacy_speed_settings()
	assert(migration_settings.swing_speed < 0.70)
	assert(migration_settings.shoot_speed < 570.0)
	migration_settings.migrate_fast_empty_return()
	assert(migration_settings.empty_retract_speed > 800.0)
	var controller: GoldMinerController = ControllerScript.new() as GoldMinerController
	root.add_child(controller)
	await process_frame
	assert(controller.state == GoldMinerController.State.MENU)
	controller.select_difficulty("hard")
	assert(controller.game_settings.difficulty_id == "hard")
	assert(controller.current_goal() > MineLevelCatalog.level_goal(0))
	assert(controller.configured_level_time(0) < MineLevelCatalog.level_time(0))
	controller.select_difficulty("easy")
	controller.open_settings()
	assert(controller.state == GoldMinerController.State.SETTINGS)
	assert(controller.hud.settings_backdrop.visible)
	controller.cancel_settings()
	assert(controller.state == GoldMinerController.State.MENU)
	controller.start_new_game()
	assert(controller.state == GoldMinerController.State.PLAYING)
	assert(controller.hooks.size() == 2)
	assert(not controller.hooks[0].animator.visible)
	assert(not controller.hooks[1].animator.visible)
	assert(is_equal_approx(controller.hooks[0].rope_origin_world().y, 238.0))
	assert(is_equal_approx(controller.hooks[1].rope_origin_world().x, 1122.0))
	assert(is_equal_approx(GoldMinerController.MINE_RECT.position.y, 242.0))
	assert(controller.hud.p1_portrait != null)
	assert(controller.hud.p2_portrait != null)
	assert(controller.hud.header_rope_connector != null)
	assert(not controller.mine_items.is_empty())
	assert(not controller.audio_director.cues.is_empty())
	assert(is_equal_approx(controller.hooks[0].shoot_speed, controller.game_settings.shoot_speed))
	assert(MineLevelCatalog.LEVEL_COUNT == 7)
	assert(MineLevelCatalog.level_goal(0) == 3000)
	assert(MineLevelCatalog.level_goal(1) == 7700)
	assert(MineLevelCatalog.level_goal(2) == 14600)
	assert(MineLevelCatalog.level_goal(6) == 57100)
	for level_index: int in range(MineLevelCatalog.LEVEL_COUNT):
		assert(is_equal_approx(MineLevelCatalog.level_time(level_index), 45.0))
		assert(MineLevelCatalog.level_goal(level_index) == MineLevelCatalog.previous_goal(level_index) + MineLevelCatalog.level_quota(level_index))
		if level_index > 0:
			assert(MineLevelCatalog.level_goal(level_index) > MineLevelCatalog.level_goal(level_index - 1))
		var level_specs: Array[MineSpawnSpec] = MineLevelCatalog.spawns(level_index)
		assert(level_specs.size() >= 13)
		var authored_value_total: int = 0
		var deep_item_count: int = 0
		var hazard_count: int = 0
		var moving_pig_count: int = 0
		var diamond_pig_count: int = 0
		for value_spec in level_specs:
			authored_value_total += value_spec.value
			if value_spec.world_position.y >= 800.0:
				deep_item_count += 1
			if value_spec.kind == "hazard_bomb":
				hazard_count += 1
			elif value_spec.kind == "mole":
				moving_pig_count += 1
			elif value_spec.kind == "diamond_pig":
				diamond_pig_count += 1
		assert(deep_item_count >= 4)
		assert(MineLevelCatalog.level_quota(level_index) >= int(float(authored_value_total) * 0.82))
		assert(MineLevelCatalog.level_quota(level_index) <= int(float(authored_value_total) * 1.20))
		controller.current_level = level_index
		controller.spawn_level()
		assert(controller.mine_items.size() >= 13)
		assert(controller.backdrop.level_index == level_index)
		assert(not String(EventCatalogScript.event_for_level(level_index).get("id", "")).is_empty())
		if level_index == 0:
			assert(hazard_count == 0)
			assert(moving_pig_count == 0)
			assert(diamond_pig_count == 0)
		elif level_index == 1:
			assert(hazard_count == 0)
			assert(moving_pig_count >= 1)
		elif level_index == 2:
			assert(hazard_count == 0)
			assert(diamond_pig_count >= 1)
		else:
			assert(hazard_count >= 1)
			assert(MineLevelCatalog.hazard_penalty(level_index) > 0.0)
	controller.current_level = 3
	controller.spawn_level()
	var hazard_item: MineItem
	for spawned_item in controller.mine_items:
		if spawned_item.is_hazard():
			hazard_item = spawned_item
			break
	assert(hazard_item != null)
	assert(not hazard_item.can_attach(controller.hooks[0]))
	var hazard_hook: MiningHook = controller.hooks[0]
	hazard_hook.state = MiningHook.State.SHOOTING
	hazard_hook.previous_endpoint = hazard_item.position + Vector2(-90.0, 0.0)
	hazard_hook.endpoint = hazard_item.position + Vector2(90.0, 0.0)
	hazard_hook.shot_direction = Vector2.RIGHT
	var hazard_time_before: float = controller.time_left
	var hazard_item_count_before: int = controller.mine_items.size()
	var hazard_score_before: int = controller.run_money
	var hazard_wallet_before: int = controller.team_wallet
	var hazard_level_income_before: int = controller.level_money
	controller.check_hook_collisions()
	assert(controller.time_left < hazard_time_before)
	assert(controller.mine_items.size() == hazard_item_count_before - 1)
	assert(controller.run_money == hazard_score_before)
	assert(controller.team_wallet == hazard_wallet_before)
	assert(controller.level_money == hazard_level_income_before)
	assert(hazard_hook.carried_item == null)
	assert(hazard_hook.state == MiningHook.State.RETRACTING)
	hazard_hook.endpoint = hazard_hook.rope_origin_world()
	hazard_hook.tick(0.05, GoldMinerController.MINE_RECT)
	assert(hazard_hook.state == MiningHook.State.SWINGING)
	controller.current_level = 0
	controller.spawn_level()
	controller.level_money = controller.current_goal()
	controller.run_money = controller.level_money
	controller.team_wallet = controller.run_money
	controller.check_goal_reached()
	assert(controller.goal_reached)
	assert(controller.state == GoldMinerController.State.PLAYING)
	controller.level_money = 0
	controller.run_money = 0
	controller.team_wallet = 0
	controller.goal_reached = false
	var final_level_has_giant_gold: bool = false
	for spec in MineLevelCatalog.spawns(2):
		if spec.kind == "giant_gold" and spec.team_lift:
			final_level_has_giant_gold = true
	assert(final_level_has_giant_gold)
	var first_item: MineItem = controller.mine_items[0]
	var first_hook: MiningHook = controller.hooks[0]
	assert(first_hook.release_hook())
	assert(first_hook.state == MiningHook.State.WINDUP)
	first_hook.tick(first_hook.windup_duration + 0.02, GoldMinerController.MINE_RECT)
	assert(first_hook.state == MiningHook.State.SHOOTING)
	first_hook.endpoint = first_item.position + Vector2(first_item.radius + 25.0, 0.0)
	first_hook.shot_direction = Vector2.LEFT
	var distance_before_assist: float = first_hook.endpoint.distance_to(first_item.position)
	controller.apply_hook_aim_assist(first_hook)
	assert(first_hook.endpoint.distance_to(first_item.position) < distance_before_assist)
	first_hook.state = MiningHook.State.SHOOTING
	first_hook.previous_endpoint = first_item.position + Vector2(-80.0, 0.0)
	first_hook.endpoint = first_item.position + Vector2(80.0, 0.0)
	controller.check_hook_collisions()
	assert(first_hook.carried_item == first_item)
	assert(first_hook.texture_for_current_state() == MiningHook.YIER_PULL)
	controller.use_dynamite(0)
	assert(first_hook.carried_item == null)
	assert(controller.p1_dynamite == 1)
	var found_throw_effect: bool = false
	for feedback_effect: Dictionary in controller.feedback_director.effects:
		if String(feedback_effect.get("type", "")) == "dynamite_throw":
			found_throw_effect = true
	assert(found_throw_effect)
	controller.reset_combo()
	assert(controller.update_delivery_combo(1, 100) == 0)
	assert(controller.update_delivery_combo(2, 100) == 8)
	assert(controller.combo_count == 2)
	assert(MineLevelCatalog.objective_target(0) == 1)
	assert(MineLevelCatalog.objective_text(0, 0).begins_with("☆"))
	assert(MineLevelCatalog.objective_text(0, 1).begins_with("★"))
	assert(MineLevelCatalog.miss_penalty(2) > MineLevelCatalog.miss_penalty(0))
	var shallow_item: MineItem = controller.mine_items[0]
	var deep_item: MineItem = controller.mine_items[0]
	for depth_item in controller.mine_items:
		if depth_item.home_position.y < shallow_item.home_position.y:
			shallow_item = depth_item
		if depth_item.home_position.y > deep_item.home_position.y:
			deep_item = depth_item
	assert(controller.depth_bonus_for_item(deep_item, 100) > controller.depth_bonus_for_item(shallow_item, 100))
	var challenge_gem: MineItem
	for challenge_item in controller.mine_items:
		if challenge_item.kind == "gem":
			challenge_gem = challenge_item
			break
	assert(challenge_gem != null)
	var wallet_before_challenge: int = controller.team_wallet
	var level_money_before_challenge: int = controller.level_money
	var run_money_before_challenge: int = controller.run_money
	var challenge_reward: int = controller.advance_objective_for_item(challenge_gem, 1)
	assert(challenge_reward == MineLevelCatalog.objective_reward(0))
	assert(controller.team_wallet == wallet_before_challenge + challenge_reward)
	assert(controller.level_money == level_money_before_challenge + challenge_reward)
	assert(controller.run_money == run_money_before_challenge + challenge_reward)
	var moving_target_count: int = 0
	for moving_spec in MineLevelCatalog.spawns(1):
		if moving_spec.motion_kind != "static":
			moving_target_count += 1
	assert(moving_target_count >= 2)
	var event_data: Dictionary = EventCatalogScript.event_for_level(0)
	controller.start_level_event(event_data)
	assert(controller.level_event_id == "gold_rush")
	assert(controller.event_value_multiplier > 1.0)
	assert(controller.hud.event_panel.visible)
	assert(controller.hud.event_total_time <= 1.25)
	assert(controller.hud.event_panel.size.y <= 64.0)
	controller.end_level_event()
	assert(is_equal_approx(controller.event_value_multiplier, 1.0))
	controller.level_money = controller.current_goal()
	controller.run_money = controller.level_money
	controller.team_wallet = controller.run_money
	var cumulative_before_next_level: int = controller.run_money
	var p1_before_next_level: int = controller.p1_money
	var p2_before_next_level: int = controller.p2_money
	controller.time_left = 0.0
	controller._process(0.0)
	assert(controller.state == GoldMinerController.State.CELEBRATION)
	assert(controller.hud.level_celebration.visible)
	controller._on_level_celebration_finished()
	assert(controller.state == GoldMinerController.State.SHOP)
	assert(controller.hud.shop_backdrop.visible)
	var wallet_before_purchase: int = controller.team_wallet
	var score_before_purchase: int = controller.run_money
	var level_income_before_purchase: int = controller.level_money
	var purchase_price: int = MineShopCatalog.price(1)
	controller.hud.shop_buttons[0].emit_signal("pressed")
	assert(controller.pull_multiplier > 1.0)
	assert(controller.team_wallet == wallet_before_purchase - purchase_price)
	assert(controller.run_money == score_before_purchase)
	assert(controller.level_money == level_income_before_purchase)
	assert(controller.hud.shop_wallet_label.text.contains(str(controller.team_wallet)))
	assert(controller.hud.shop_summary_label.text.contains("已购物 -$%d" % purchase_price))
	assert(controller.hud.shop_buttons[0].disabled)
	var wallet_after_first_purchase: int = controller.team_wallet
	controller.hud.shop_buttons[0].emit_signal("pressed")
	assert(controller.team_wallet == wallet_after_first_purchase)
	var p1_dynamite_before_supply: int = controller.p1_dynamite
	var p2_dynamite_before_supply: int = controller.p2_dynamite
	var diamond_multiplier_before_lamp: float = controller.diamond_multiplier
	controller.hud.shop_buttons[1].emit_signal("pressed")
	controller.hud.shop_buttons[2].emit_signal("pressed")
	var total_purchase_cost: int = MineShopCatalog.price(1) + MineShopCatalog.price(2) + MineShopCatalog.price(3)
	assert(controller.team_wallet == wallet_before_purchase - total_purchase_cost)
	assert(controller.run_money == score_before_purchase)
	assert(controller.p1_dynamite == p1_dynamite_before_supply + 1)
	assert(controller.p2_dynamite == p2_dynamite_before_supply + 1)
	assert(is_equal_approx(controller.diamond_multiplier, diamond_multiplier_before_lamp + 0.35))
	assert(controller.hud.shop_summary_label.text.contains("已购物 -$%d" % total_purchase_cost))
	assert(controller.hud.shop_buttons[1].disabled)
	assert(controller.hud.shop_buttons[2].disabled)
	var wallet_after_purchase: int = controller.team_wallet
	controller.continue_to_next_level()
	assert(controller.state == GoldMinerController.State.PLAYING)
	assert(controller.current_level == 1)
	assert(controller.run_money == cumulative_before_next_level)
	assert(controller.level_start_money == cumulative_before_next_level)
	assert(controller.p1_money == p1_before_next_level)
	assert(controller.p2_money == p2_before_next_level)
	assert(controller.level_money == 0)
	assert(controller.team_wallet == wallet_after_purchase)
	assert(controller.hud.goal_progress_bar.current_amount == controller.run_money)
	assert(controller.current_goal() == MineLevelCatalog.level_goal(1))
	assert(controller.run_money < controller.current_goal())
	controller.current_level = MineLevelCatalog.LEVEL_COUNT - 1
	controller.resolve_level(true)
	assert(controller.state == GoldMinerController.State.CELEBRATION)
	controller._on_level_celebration_finished()
	assert(controller.state == GoldMinerController.State.VICTORY)
	controller.return_to_menu()
	assert(controller.state == GoldMinerController.State.MENU)
	assert(controller.mine_items.is_empty())
	assert(controller.team_wallet == 0)
	assert(controller.run_money == 0)
	assert(is_equal_approx(controller.pull_multiplier, 1.0))
	assert(is_equal_approx(controller.diamond_multiplier, 1.0))
	assert(controller.purchased_shop_choices.is_empty())
	# Team deliveries keep the combo chain alive for either miner.
	controller.reset_combo()
	controller.update_delivery_combo(3, 100)
	assert(controller.update_delivery_combo(1, 100) > 0)
	# Pause freezes the clock and resume continues it.
	controller.start_new_game()
	var time_before_pause: float = controller.time_left
	controller.pause_game()
	assert(controller.state == GoldMinerController.State.PAUSED)
	assert(paused)
	await process_frame
	await process_frame
	assert(is_equal_approx(controller.time_left, time_before_pause))
	controller.resume_game()
	assert(controller.state == GoldMinerController.State.PLAYING)
	assert(not paused)
	# Retry restores the run as it was when the failed level started.
	controller.run_money = 1234
	controller.team_wallet = 777
	controller.p1_dynamite = 0
	controller.take_level_snapshot()
	controller.run_money = 2000
	controller.team_wallet = 50
	controller.resolve_level(false)
	assert(controller.state == GoldMinerController.State.GAME_OVER)
	controller.retry_level()
	assert(controller.state == GoldMinerController.State.PLAYING)
	assert(controller.run_money == 1234)
	assert(controller.team_wallet == 777)
	assert(controller.p1_dynamite == 0)
	# A hook that is still reeling in keeps the level open briefly after time runs out.
	controller.time_left = 0.0
	controller.hooks[0].state = MiningHook.State.CARRYING
	await process_frame
	assert(controller.state == GoldMinerController.State.PLAYING)
	controller.hooks[0].state = MiningHook.State.SWINGING
	controller.hooks[1].state = MiningHook.State.SWINGING
	await process_frame
	assert(controller.state != GoldMinerController.State.PLAYING)
	controller.return_to_menu()
	print("GoldMiner smoke test passed")
	controller.queue_free()
	await process_frame
	await process_frame
	# Let the dummy audio server release procedural playback handles before the
	# headless process exits; gameplay scenes do this naturally during rendering.
	await create_timer(1.0).timeout
	quit(0)
