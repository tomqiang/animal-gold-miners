class_name MineEventCatalog
## One authored event per mine. The controller interprets the compact event id;
## presentation text stays data-driven and future levels can add new entries.

static func event_for_level(index: int) -> Dictionary:
	match clampi(index, 0, 6):
		0:
			return {
				"id": "gold_rush",
				"trigger_elapsed": 27.0,
				"duration": 12.0,
				"title": "黄金潮来了！",
				"body": "发光金块在 12 秒内价值提升 25%",
			}
		1:
			return {
				"id": "crystal_rain",
				"trigger_elapsed": 25.0,
				"duration": 13.0,
				"title": "水晶雨！",
				"body": "两颗奖励钻石落入矿洞，快分头瞄准",
			}
		2:
			return {
				"id": "moonlight_lift",
				"trigger_elapsed": 24.0,
				"duration": 14.0,
				"title": "月光共鸣！",
				"body": "重型黄金暂时更容易拉动，双人牵引加速",
			}
		3:
			return {
				"id": "gold_rush",
				"trigger_elapsed": 22.0,
				"duration": 10.0,
				"title": "熔火金脉苏醒！",
				"body": "发红光的黄金在 10 秒内价值提升 25%",
			}
		4:
			return {
				"id": "crystal_rain",
				"trigger_elapsed": 21.0,
				"duration": 11.0,
				"title": "冰晶坠落！",
				"body": "两颗奖励晶钻出现，左右矿工各自锁定一颗",
			}
		5:
			return {
				"id": "gold_rush",
				"trigger_elapsed": 20.0,
				"duration": 10.0,
				"title": "王室宝藏发光了！",
				"body": "黄金短暂升值，优先抓已经瞄准的深层目标",
			}
		_:
			return {
				"id": "moonlight_lift",
				"trigger_elapsed": 18.0,
				"duration": 12.0,
				"title": "星核共鸣！",
				"body": "最终矿洞重物暂时加速，立即进行双人牵引",
			}
