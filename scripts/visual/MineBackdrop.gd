class_name MineBackdrop
extends Node2D
## Visual-only cave layers.  Gameplay remains in the hook and item nodes.

var time: float = 0.0
var level_index: int = 0

const FLOWER_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_01_flower.png")
const MUSHROOM_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_02_mushroom.png")
const MOON_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_03_moon.png")
const LAVA_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_04_lava.png")
const ICE_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_05_ice.png")
const VAULT_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_06_vault.png")
const STARLIGHT_BACKGROUND: Texture2D = preload("res://assets/backgrounds/mine_07_starlight.png")

func set_level(index: int) -> void:
	level_index = clampi(index, 0, 6)
	queue_redraw()

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color("081826"), true)
	var background_texture: Texture2D = texture_for_level(level_index)
	var texture_size: Vector2 = background_texture.get_size()
	# Crop instead of stretching: the generated art keeps its painted proportions
	# while the middle remains a clean gameplay canvas at any 16:9 resolution.
	var source_height: float = texture_size.x * 854.0 / 1920.0
	var source_y: float = clampf((texture_size.y - source_height) * 0.38, 0.0, maxf(0.0, texture_size.y - source_height))
	draw_texture_rect_region(background_texture, Rect2(0.0, 226.0, 1920.0, 854.0), Rect2(0.0, source_y, texture_size.x, source_height), Color.WHITE)
	# A restrained veil keeps gold, diamonds and the hook brighter than the art.
	draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.035, 0.055, 0.08, 0.12), true)
	draw_level_theme()
	# One slim lip is enough to separate the information desk from the mine.
	draw_rect(Rect2(0.0, 232.0, 1920.0, 10.0), Color("5a351d"), true)
	draw_line(Vector2(0.0, 232.0), Vector2(1920.0, 232.0), Color("ffe29a"), 3.0)
	draw_rect(Rect2(0, 1018, 1920, 62), Color("101c2a"), true)
	draw_line(Vector2(0, 1018), Vector2(1920, 1018), Color("6f9d82"), 3.0)

func texture_for_level(index: int) -> Texture2D:
	match clampi(index, 0, 6):
		1: return MUSHROOM_BACKGROUND
		2: return MOON_BACKGROUND
		3: return LAVA_BACKGROUND
		4: return ICE_BACKGROUND
		5: return VAULT_BACKGROUND
		6: return STARLIGHT_BACKGROUND
		_: return FLOWER_BACKGROUND

func draw_level_theme() -> void:
	match level_index:
		1:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.26, 0.12, 0.34, 0.18), true)
			for spore_index: int in range(12):
				var spore_x: float = 110.0 + float((spore_index * 167) % 1710)
				var spore_y: float = 330.0 + float((spore_index * 83) % 570)
				draw_circle(Vector2(spore_x, spore_y), 5.0, Color(0.82, 0.54, 1.0, 0.18))
		2:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.10, 0.23, 0.40, 0.22), true)
			draw_colored_polygon(PackedVector2Array([Vector2(180.0, 226.0), Vector2(540.0, 226.0), Vector2(880.0, 1018.0), Vector2(570.0, 1018.0)]), Color(0.58, 0.78, 1.0, 0.055))
		3:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.38, 0.10, 0.04, 0.24), true)
			for crack_index: int in range(8):
				var crack_start: Vector2 = Vector2(180.0 + float(crack_index) * 220.0, 910.0 - float(crack_index % 3) * 115.0)
				draw_polyline(PackedVector2Array([crack_start, crack_start + Vector2(34.0, -20.0), crack_start + Vector2(18.0, -54.0), crack_start + Vector2(58.0, -82.0)]), Color(1.0, 0.34, 0.08, 0.24), 4.0)
		4:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.18, 0.56, 0.70, 0.20), true)
			for shard_index: int in range(10):
				var shard_center: Vector2 = Vector2(120.0 + float(shard_index) * 185.0, 320.0 + float((shard_index * 107) % 590))
				draw_colored_polygon(PackedVector2Array([shard_center + Vector2(0.0, -13.0), shard_center + Vector2(7.0, 0.0), shard_center + Vector2(0.0, 16.0), shard_center + Vector2(-7.0, 0.0)]), Color(0.62, 0.93, 1.0, 0.19))
		5:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.32, 0.16, 0.38, 0.20), true)
			for column_x: float in [120.0, 1800.0]:
				draw_rect(Rect2(column_x - 28.0, 270.0, 56.0, 610.0), Color(0.78, 0.58, 0.22, 0.13), true)
				draw_rect(Rect2(column_x - 42.0, 260.0, 84.0, 18.0), Color(0.95, 0.73, 0.30, 0.16), true)
		6:
			draw_rect(Rect2(0.0, 226.0, 1920.0, 792.0), Color(0.08, 0.06, 0.25, 0.30), true)
			for star_index: int in range(22):
				var star_x: float = 70.0 + float((star_index * 227) % 1780)
				var star_y: float = 260.0 + float((star_index * 113) % 680)
				var star_alpha: float = 0.14 + sin(time * 2.2 + float(star_index)) * 0.06
				draw_circle(Vector2(star_x, star_y), 2.5, Color(0.72, 0.86, 1.0, star_alpha))
		_:
			pass
