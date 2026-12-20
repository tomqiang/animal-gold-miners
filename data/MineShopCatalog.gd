class_name MineShopCatalog
## Shared shop data so prices and descriptions cannot drift between gameplay
## validation and the merchant UI.

const CHOICE_COUNT: int = 3

static func price(choice: int) -> int:
	match choice:
		1: return 180
		2: return 120
		3: return 220
		_: return 999999

static func card_text(choice: int, is_bought: bool) -> String:
	var status: String = "已装入矿车 ✓" if is_bought else "$ %d" % price(choice)
	match choice:
		1: return "1 · 大力卷轴\n拉取速度 +25%%\n\n%s" % status
		2: return "2 · 炸药补给\n一二、布布各 +1\n\n%s" % status
		3: return "3 · 幸运灯\n钻石、福袋 +35%%\n\n%s" % status
		_: return ""
