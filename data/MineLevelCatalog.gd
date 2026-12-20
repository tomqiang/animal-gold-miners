class_name MineLevelCatalog
## Pure level data.  Each mine is hand-authored for readable hook lanes and
## fair two-player opportunities rather than relying on opaque random layouts.

const LEVEL_COUNT: int = 7

static func level_name(index: int) -> String:
	return ["花田浅矿洞", "蘑菇晶洞", "月光黄金矿", "熔岩旧矿井", "冰晶深谷", "失落王室矿库", "星辉地心"][clampi(index, 0, LEVEL_COUNT - 1)]

static func level_goal(index: int) -> int:
	# Gold Miner uses a cumulative campaign target: money earned in an earlier
	# mine remains useful in every later mine.  Each quota below is the intended
	# new income for that mine; level_goal() exposes the running threshold.
	var clamped_index: int = clampi(index, 0, LEVEL_COUNT - 1)
	var cumulative_target: int = 0
	for goal_index: int in range(clamped_index + 1):
		cumulative_target += level_quota(goal_index)
	return cumulative_target

static func level_quota(index: int) -> int:
	# Per-mine additions: 3000, 4700, 6900, 7800, 9000, 11200, 14500.
	# The resulting cumulative curve is:
	# 3000 -> 7700 -> 14600 -> 22400 -> 31400 -> 42600 -> 57100.
	return [3000, 4700, 6900, 7800, 9000, 11200, 14500][clampi(index, 0, LEVEL_COUNT - 1)]

static func previous_goal(index: int) -> int:
	if index <= 0:
		return 0
	return level_goal(index - 1)

static func level_time(_index: int) -> float:
	# Every mine uses the same readable 45-second round. Difficulty and the
	# optional settings multiplier may still tune this base value.
	return 45.0

static func objective_type(index: int) -> String:
	return ["gem", "moving", "team_lift", "moving", "gem", "team_lift", "team_lift"][clampi(index, 0, LEVEL_COUNT - 1)]

static func objective_target(index: int) -> int:
	return [1, 2, 1, 3, 2, 1, 2][clampi(index, 0, LEVEL_COUNT - 1)]

static func objective_text(index: int, progress: int) -> String:
	var target: int = objective_target(index)
	var medal: String = "★" if progress >= target else "☆"
	match objective_type(index):
		"gem": return "%s 奖励挑战：收集钻石 %d/%d · +$%d" % [medal, mini(progress, target), target, objective_reward(index)]
		"moving": return "%s 奖励挑战：抓移动宝物 %d/%d · +$%d" % [medal, mini(progress, target), target, objective_reward(index)]
		"team_lift": return "%s 奖励挑战：双人牵引 %d/%d · +$%d" % [medal, mini(progress, target), target, objective_reward(index)]
		_: return "奖励挑战：完成"

static func objective_reward(index: int) -> int:
	return [160, 260, 420, 520, 650, 780, 1000][clampi(index, 0, LEVEL_COUNT - 1)]

static func miss_penalty(index: int) -> float:
	return [0.8, 1.2, 1.6, 1.8, 2.0, 2.2, 2.4][clampi(index, 0, LEVEL_COUNT - 1)]

static func hazard_penalty(index: int) -> float:
	# Hazard bombs start in the fourth mine. They punish careless timing without
	# deleting score or ending a run outright.
	return [0.0, 0.0, 0.0, 2.4, 2.8, 3.2, 3.6][clampi(index, 0, LEVEL_COUNT - 1)]

static func instruction(index: int) -> String:
	match clampi(index, 0, LEVEL_COUNT - 1):
		1: return "普通移动小猪首次出现。判断它的路线再放钩；抓住 2 个移动宝物还有额外奖励。"
		2: return "叼钻石小猪价值更高但移动更快。前两关的超额收入会减少本关压力，巨型黄金需要双人牵引。"
		3: return "危险炸弹首次出现：钩到会爆炸并扣时间，红色警戒圈内不要放钩。两人分别清理左右安全路线。"
		4: return "冰晶与叼钻石小猪都会移动，矿区里还有更多危险炸弹。先判断安全轨迹，再争夺深层高分目标。"
		5: return "王室矿库的重物和危险炸弹更多。随身炸药留给大石头，双人黄金能快速拉高累计收入。"
		6: return "最终矿洞同时考验移动目标、危险炸弹与双人牵引。优先星核金，再用快速宝物补齐最后金额。"
		_: return "每关目标按探险累计收入计算；以前赚到的钱会保留。提前达标不会停表，继续抓取还能帮助后续关卡。"

static func intro_tip(index: int) -> String:
	match clampi(index, 0, LEVEL_COUNT - 1):
		1: return "新元素：移动小猪 · 预判路线再放钩"
		2: return "新元素：叼钻石小猪 · 高价值、会移动、受幸运灯加成"
		3: return "新危险：爆炸矿弹 · 红圈内不要放钩，碰到会扣时间"
		4: return "冰晶深谷：移动宝物与 2 枚危险矿弹同时出现"
		5: return "王室矿库：重物、移动小猪与危险矿弹混合路线"
		6: return "最终挑战：双人牵引、快速小猪与 3 枚危险矿弹"
		_: return "教学关：先熟悉摆动与放钩，所有目标保持静止"

static func spawns(index: int) -> Array[MineSpawnSpec]:
	var specs: Array[MineSpawnSpec] = []
	match clampi(index, 0, LEVEL_COUNT - 1):
		0:
			# The first mine deliberately contains several fast, good targets.
			# It teaches aiming and dynamite before asking for team lifting.
			specs.append(MineSpawnSpec.new("gold_small", Vector2(490, 430), 180, 1.0))
			specs.append(MineSpawnSpec.new("gem", Vector2(670, 510), 400, 0.55))
			specs.append(MineSpawnSpec.new("rock", Vector2(850, 440), 40, 3.4))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1080, 470), 340, 2.25))
			specs.append(MineSpawnSpec.new("bag", Vector2(1410, 425), 240, 1.1))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(560, 880), 620, 4.15))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(820, 810), 300, 2.25))
			specs.append(MineSpawnSpec.new("gem", Vector2(1120, 880), 400, 0.55))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1390, 820), 340, 2.25))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(350, 610), 190, 1.0))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(980, 600), 200, 1.0))
			specs.append(MineSpawnSpec.new("bag", Vector2(1240, 610), 240, 1.05))
			specs.append(MineSpawnSpec.new("rock", Vector2(1570, 560), 40, 3.6))
		1:
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(490, 470), 360, 2.3))
			specs.append(MineSpawnSpec.new("gem", Vector2(720, 390), 440, 0.55, false, "sway_x", 68.0, 0.92))
			specs.append(MineSpawnSpec.new("rock", Vector2(910, 510), 45, 3.4))
			specs.append(MineSpawnSpec.new("bag", Vector2(1120, 440), 260, 1.15))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1415, 500), 680, 4.3))
			specs.append(MineSpawnSpec.new("mole", Vector2(620, 820), 320, 0.75))
			specs.append(MineSpawnSpec.new("gem", Vector2(850, 900), 440, 0.55, false, "orbit", 48.0, 0.86))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(1050, 820), 180, 1.0))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1320, 900), 360, 2.3))
			specs.append(MineSpawnSpec.new("rock", Vector2(1540, 820), 45, 3.4))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(370, 620), 210, 1.0))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1030, 600), 390, 2.4))
			specs.append(MineSpawnSpec.new("gem", Vector2(1240, 610), 500, 0.52, false, "sway_y", 42.0, 0.96))
			specs.append(MineSpawnSpec.new("rock", Vector2(1630, 590), 40, 3.8))
		2:
			# First co-op checkpoint: one central giant teaches shared lifting.
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(480, 450), 400, 2.45))
			specs.append(MineSpawnSpec.new("gem", Vector2(650, 390), 520, 0.48, false, "sway_y", 46.0, 1.02))
			specs.append(MineSpawnSpec.new("rock", Vector2(830, 480), 35, 4.1))
			specs.append(MineSpawnSpec.new("bag", Vector2(1010, 410), 320, 1.0))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1240, 470), 400, 2.45))
			specs.append(MineSpawnSpec.new("gem", Vector2(1460, 430), 520, 0.48, false, "sway_x", 72.0, 0.90))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(520, 900), 760, 4.8))
			specs.append(MineSpawnSpec.new("diamond_pig", Vector2(760, 810), 700, 0.76, false, "sway_x", 94.0, 1.35))
			specs.append(MineSpawnSpec.new("giant_gold", Vector2(960, 875), 1450, 8.6, true))
			specs.append(MineSpawnSpec.new("mole", Vector2(1180, 810), 370, 0.70))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1430, 900), 760, 4.8))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(350, 590), 230, 1.0))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1040, 585), 450, 2.55))
			specs.append(MineSpawnSpec.new("gem", Vector2(1580, 600), 580, 0.46, false, "orbit", 44.0, 0.90))
			specs.append(MineSpawnSpec.new("rock", Vector2(350, 865), 40, 4.2))
		3:
			# Safe shallow targets sit beside riskier deep lanes; lava-themed motion
			# keeps the layout lively without introducing another input or rule.
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(430, 420), 470, 2.5))
			specs.append(MineSpawnSpec.new("rock", Vector2(590, 505), 45, 4.2))
			specs.append(MineSpawnSpec.new("gem", Vector2(730, 400), 620, 0.52, false, "sway_x", 64.0, 0.95))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(865, 610), 900, 4.9))
			specs.append(MineSpawnSpec.new("bag", Vector2(1030, 420), 360, 1.1))
			specs.append(MineSpawnSpec.new("rock", Vector2(1190, 520), 50, 4.5))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1400, 455), 480, 2.5, false, "sway_x", 55.0, 0.82))
			specs.append(MineSpawnSpec.new("gem", Vector2(1540, 640), 640, 0.50))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(500, 900), 980, 5.1))
			specs.append(MineSpawnSpec.new("mole", Vector2(740, 820), 440, 0.76))
			specs.append(MineSpawnSpec.new("rock", Vector2(970, 900), 55, 4.8))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1280, 900), 1020, 5.2))
			specs.append(MineSpawnSpec.new("mole", Vector2(1510, 835), 450, 0.74))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(350, 650), 250, 1.0))
			specs.append(MineSpawnSpec.new("gem", Vector2(1090, 650), 690, 0.48, false, "orbit", 45.0, 0.86))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1180, 735), 0, 0.1))
		4:
			# Crystal valley offers several fast scoring choices, but moving gems
			# share angles with low-value rocks and reward deliberate timing.
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(440, 430), 540, 2.55))
			specs.append(MineSpawnSpec.new("gem", Vector2(620, 430), 720, 0.48, false, "sway_y", 48.0, 1.02))
			specs.append(MineSpawnSpec.new("rock", Vector2(775, 520), 45, 4.6))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(900, 465), 980, 5.0))
			specs.append(MineSpawnSpec.new("bag", Vector2(1080, 420), 440, 1.0))
			specs.append(MineSpawnSpec.new("gem", Vector2(1300, 510), 740, 0.48, false, "orbit", 52.0, 0.88))
			specs.append(MineSpawnSpec.new("rock", Vector2(1500, 455), 50, 4.7))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(450, 900), 1080, 5.2))
			specs.append(MineSpawnSpec.new("diamond_pig", Vector2(680, 820), 800, 0.74, false, "sway_x", 108.0, 1.55))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(900, 870), 580, 2.6, false, "sway_y", 55.0, 0.82))
			specs.append(MineSpawnSpec.new("gem", Vector2(1150, 910), 780, 0.46, false, "sway_x", 54.0, 0.94))
			specs.append(MineSpawnSpec.new("rock", Vector2(1350, 830), 50, 4.7))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1570, 900), 1120, 5.3))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(350, 620), 270, 1.0))
			specs.append(MineSpawnSpec.new("gem", Vector2(1560, 620), 830, 0.44, false, "sway_y", 50.0, 0.98))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1030, 710), 0, 0.1))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1460, 700), 0, 0.1))
		5:
			# The royal vault is deliberately weight-heavy, making shop upgrades and
			# dynamite valuable while retaining several quick recovery targets.
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(410, 430), 620, 2.7))
			specs.append(MineSpawnSpec.new("gem", Vector2(610, 400), 820, 0.46, false, "sway_x", 72.0, 0.90))
			specs.append(MineSpawnSpec.new("rock", Vector2(790, 500), 40, 5.0))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(920, 470), 1180, 5.5))
			specs.append(MineSpawnSpec.new("bag", Vector2(1090, 420), 520, 1.0))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1310, 500), 1200, 5.6))
			specs.append(MineSpawnSpec.new("gem", Vector2(1520, 430), 840, 0.45, false, "sway_y", 58.0, 1.0))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(450, 900), 1320, 5.8))
			specs.append(MineSpawnSpec.new("mole", Vector2(690, 820), 560, 0.70))
			specs.append(MineSpawnSpec.new("giant_gold", Vector2(960, 885), 1900, 9.2, true))
			specs.append(MineSpawnSpec.new("diamond_pig", Vector2(1210, 820), 900, 0.72, false, "sway_x", 118.0, 1.72))
			specs.append(MineSpawnSpec.new("rock", Vector2(1400, 830), 45, 5.2))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1600, 900), 1360, 5.9))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(350, 620), 290, 1.0))
			specs.append(MineSpawnSpec.new("gem", Vector2(1510, 650), 910, 0.42, false, "orbit", 50.0, 0.94))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(790, 700), 0, 0.1))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1390, 700), 0, 0.1))
		6:
			# Final score attack: two shared star-core nuggets create obvious co-op
			# anchors while fast gems let either player finish a narrow shortfall.
			specs.append(MineSpawnSpec.new("gem", Vector2(410, 420), 920, 0.44, false, "sway_y", 52.0, 1.04))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(600, 450), 680, 2.8))
			specs.append(MineSpawnSpec.new("rock", Vector2(770, 520), 35, 5.4))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(910, 430), 1460, 6.0))
			specs.append(MineSpawnSpec.new("bag", Vector2(1080, 400), 620, 0.95))
			specs.append(MineSpawnSpec.new("gold_large", Vector2(1280, 465), 1480, 6.1))
			specs.append(MineSpawnSpec.new("gem", Vector2(1510, 430), 940, 0.42, false, "orbit", 58.0, 0.92))
			specs.append(MineSpawnSpec.new("mole", Vector2(430, 820), 640, 0.68))
			specs.append(MineSpawnSpec.new("giant_gold", Vector2(700, 885), 2100, 9.6, true))
			specs.append(MineSpawnSpec.new("gem", Vector2(960, 800), 980, 0.40, false, "sway_x", 58.0, 1.02))
			specs.append(MineSpawnSpec.new("giant_gold", Vector2(1220, 885), 2150, 9.8, true))
			specs.append(MineSpawnSpec.new("diamond_pig", Vector2(1480, 820), 1000, 0.68, false, "sway_x", 128.0, 1.90))
			specs.append(MineSpawnSpec.new("rock", Vector2(1630, 900), 35, 5.5))
			specs.append(MineSpawnSpec.new("gold_small", Vector2(340, 600), 310, 1.0))
			specs.append(MineSpawnSpec.new("gold_medium", Vector2(1600, 600), 740, 2.9))
			specs.append(MineSpawnSpec.new("rock", Vector2(980, 940), 35, 5.6))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(820, 690), 0, 0.1))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1160, 660), 0, 0.1))
			specs.append(MineSpawnSpec.new("hazard_bomb", Vector2(1540, 705), 0, 0.1))
	return specs
