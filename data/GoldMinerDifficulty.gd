class_name GoldMinerDifficulty
## Difficulty changes only existing numeric pressure. Controls, item rules and
## level layouts stay identical, so switching modes adds challenge, not study.

const EASY: String = "easy"
const NORMAL: String = "normal"
const HARD: String = "hard"
const EXTREME: String = "extreme"

static func normalize(difficulty_id: String) -> String:
	if difficulty_id == NORMAL or difficulty_id == HARD or difficulty_id == EXTREME:
		return difficulty_id
	return EASY

static func display_name(difficulty_id: String) -> String:
	match normalize(difficulty_id):
		NORMAL: return "标准"
		HARD: return "困难"
		EXTREME: return "极限"
		_: return "轻松"

static func description(difficulty_id: String) -> String:
	match normalize(difficulty_id):
		NORMAL: return "目标 +18% · 时间 -8% · 辅助略少"
		HARD: return "目标 +38% · 时间 -18% · 惩罚更高"
		EXTREME: return "目标 +58% · 时间 -26% · 微弱吸附"
		_: return "当前平衡 · 完整吸附 · 适合熟悉关卡"

static func goal_multiplier(difficulty_id: String) -> float:
	match normalize(difficulty_id):
		NORMAL: return 1.18
		HARD: return 1.38
		EXTREME: return 1.58
		_: return 1.0

static func time_multiplier(difficulty_id: String) -> float:
	match normalize(difficulty_id):
		NORMAL: return 0.92
		HARD: return 0.82
		EXTREME: return 0.74
		_: return 1.0

static func miss_multiplier(difficulty_id: String) -> float:
	match normalize(difficulty_id):
		NORMAL: return 1.15
		HARD: return 1.35
		EXTREME: return 1.55
		_: return 1.0

static func assist_multiplier(difficulty_id: String) -> float:
	match normalize(difficulty_id):
		NORMAL: return 0.84
		HARD: return 0.66
		EXTREME: return 0.46
		_: return 1.0
