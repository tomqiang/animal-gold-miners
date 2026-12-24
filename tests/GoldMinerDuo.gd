extends SceneTree
## Two controllers wired together, as if on two devices.  Run with:
## godot --headless --fixed-fps 60 --path . -s res://tests/GoldMinerDuo.gd

const ControllerScript: Script = preload("res://scripts/game/GoldMinerController.gd")
const S: Dictionary = GoldMinerController.State
var failures: int = 0
var worst_gap: float = 0.0

func _init() -> void:
	call_deferred("run_test")

func check(is_true: bool, what: String) -> void:
	if not is_true:
		failures += 1
		push_error("FAILED: " + what)
		print("FAILED: ", what)

func make_device() -> GoldMinerController:
	var controller: GoldMinerController = ControllerScript.new() as GoldMinerController
	controller.sync = MineSync.new()
	var link: DuoLink = DuoLink.new()
	controller.sync.link = link
	controller.sync.add_child(link)
	return controller

func join(a: GoldMinerController, b: GoldMinerController) -> void:
	a.sync.link.test_peer = b.sync.link
	b.sync.link.test_peer = a.sync.link

func say(c: GoldMinerController, message: Dictionary) -> void:
	c.sync.link.test_inbox.append(message)

func frames(count: int) -> void:
	for i: int in range(count):
		await process_frame

func ids(c: GoldMinerController) -> Array:
	var list: Array = []
	for item: MineItem in c.mine_items:
		if is_instance_valid(item):
			list.append(item.net_id)
	list.sort()
	return list

func same_mine(a: GoldMinerController, b: GoldMinerController, what: String) -> void:
	check(a.state == b.state, what + ": state %d %d" % [a.state, b.state])
	check(ids(a) == ids(b), what + ": items %s %s" % [ids(a), ids(b)])
	check(a.run_money == b.run_money and a.current_level == b.current_level, what + ": money or level")
	check(absf(a.time_left - b.time_left) < 0.2, what + ": clock %f %f" % [a.time_left, b.time_left])
	for item: MineItem in a.mine_items:
		var other: MineItem = b.sync.item_with_id(item.net_id)
		if other != null:
			var gap: float = item.position.distance_to(other.position)
			if item.hook_owners.is_empty():
				worst_gap = maxf(worst_gap, gap)
			check(gap < 60.0, what + ": item %d is %f away" % [item.net_id, gap])

func run_test() -> void:
	var a: GoldMinerController = make_device()
	var b: GoldMinerController = make_device()
	join(a, b)
	root.add_child(a)
	root.add_child(b)
	await frames(3)
	a.select_difficulty("easy")
	say(a, {"k": "@start", "role": 0, "fresh": true, "host": true})
	say(b, {"k": "@start", "role": 1, "fresh": true, "host": false})
	await frames(8)
	check(b.sync.is_replica() and b.sync.known, "replica has the mine")
	same_mine(a, b, "start")
	check(b.hud.overlay.visible == false, "menu closed on replica")

	# Partner drops the second hook, never the first.
	b.sync.cast_mine()
	check(b.hooks[1].state == MiningHook.State.WINDUP, "own hook answers at once")
	await frames(6)
	check(a.hooks[1].state != MiningHook.State.SWINGING and a.hooks[0].state == MiningHook.State.SWINGING, "host released hook 2 only")

	# Play whole levels: both cast whenever they can.
	var casts: int = 0
	var compared: int = 0
	for frame: int in range(60 * 75):
		await process_frame
		if a.state != S.PLAYING:
			break
		if frame % 37 == 0:
			a.sync.cast_mine()
			casts += 1
		if frame % 53 == 0:
			b.sync.cast_mine()
		if frame % 400 == 399 and b.hooks[1].carried_item != null:
			b.use_dynamite(1)
		if frame % 90 == 0:
			compared += 1
			same_mine(a, b, "frame %d" % frame)
	print("level 1 over: state ", a.state, " money ", a.run_money, " p1 ", a.p1_money, " p2 ", a.p2_money, " compared ", compared, " worst idle gap ", worst_gap)
	check(a.p2_money > 0, "player 2 earned something")
	await frames(6)
	check(b.state == a.state, "result state mirrored")

	# Reach the shop whatever the score was.
	if a.state == S.GAME_OVER:
		check(b.hud.overlay.visible and b.hud.overlay_action_row.visible, "game over panel on replica")
		b._on_overlay_action("retry")
		await frames(6)
		same_mine(a, b, "retry by replica")
		a.run_money = a.current_goal() + 900
		a.team_wallet = a.run_money
		a.time_left = 0.01
		await frames(4)
	check(a.state == S.CELEBRATION and b.state == S.CELEBRATION, "celebration on both")
	for i: int in range(600):
		await process_frame
		if a.state == S.SHOP and b.state == S.SHOP:
			break
	check(b.hud.shop_backdrop.visible, "shop on replica")
	var wallet: int = a.team_wallet
	b.purchase_shop_item(2)
	await frames(6)
	check(a.team_wallet < wallet and bool(a.purchased_shop_choices.get(2, false)), "replica can buy")
	check(b.hud.shop_buttons[1].disabled, "bought item is greyed on replica")
	b.continue_to_next_level()
	await frames(8)
	check(a.current_level == 1, "next level by replica")
	same_mine(a, b, "level 2")
	check(a.p1_dynamite == b.p1_dynamite, "dynamite count")

	# Pause and resume from either side.
	b.pause_game()
	await frames(6)
	check(a.state == S.PAUSED and b.state == S.PAUSED and paused, "paused by replica")
	check(b.hud.overlay.visible, "pause panel on replica")
	a.resume_game()
	await frames(6)
	same_mine(a, b, "resumed")
	check(not b.hud.overlay.visible, "pause panel gone")
	a.sync.cast_mine()
	b.sync.cast_mine()
	await frames(70)

	# The replica reloads its page.
	var c: GoldMinerController = make_device()
	b.sync.link.active = false
	b.queue_free()
	join(a, c)
	root.add_child(c)
	await frames(2)
	say(a, {"k": "@away"})
	await frames(2)
	check(a.state == S.PAUSED, "host pauses while partner is away")
	a.resume_game()
	check(a.state == S.PAUSED, "cannot resume alone")
	say(c, {"k": "@start", "role": 1, "fresh": false, "host": false})
	await frames(1)
	say(c, {"k": "@mate", "fresh": true})
	say(a, {"k": "@mate", "fresh": true})
	await frames(8)
	same_mine(a, c, "replica reloaded")
	check(c.hud.overlay.visible, "pause panel after reload")
	c.resume_game()
	await frames(20)
	same_mine(a, c, "playing after reload")

	# The host reloads: the replica gives the mine back.
	var money: int = a.run_money
	var items: Array = ids(a)
	var d: GoldMinerController = make_device()
	a.sync.link.active = false
	a.queue_free()
	join(d, c)
	root.add_child(d)
	say(c, {"k": "@away"})
	await frames(3)
	check(c.state == S.PAUSED, "replica stops while host is away")
	say(d, {"k": "@start", "role": 0, "fresh": false, "host": true})
	await frames(2)
	say(d, {"k": "@mate", "fresh": true})
	say(c, {"k": "@mate", "fresh": true})
	await frames(10)
	check(d.run_money == money and ids(d) == items and d.current_level == 1, "mine came back to host")
	same_mine(d, c, "host reloaded")
	check(d.state == S.PAUSED, "restored mine waits: %d" % d.state)
	c.resume_game()
	await frames(30)
	same_mine(d, c, "playing after host reload")

	# Quit to menu together, then leave the room.
	c.return_to_menu()
	await frames(8)
	check(d.state == S.MENU and c.state == S.MENU and c.mine_items.is_empty(), "menu on both")
	c.select_difficulty("hard")
	await frames(6)
	check(d.game_settings.difficulty_id == "hard", "difficulty by replica")
	c.start_new_game()
	await frames(8)
	same_mine(d, c, "new game by replica")
	check(c.current_goal() == d.current_goal(), "same goal")
	say(c, {"k": "@leave"})
	await frames(4)
	check(c.state == S.MENU and not c.sync.is_online(), "left the room")
	c.start_new_game()
	await frames(4)
	check(c.state == S.PLAYING, "single device still works")
	c.hooks[0].release_hook()
	await frames(60)
	print("GoldMiner duo test ", "passed" if failures == 0 else "FAILED %d" % failures)
	quit(0 if failures == 0 else 1)
