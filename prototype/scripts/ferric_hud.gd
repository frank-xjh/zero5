class_name FerricHud
extends Control

const HUD_LAYOUT := preload("res://scripts/rmz_hud_gauge_layout.gd")
const HUD_ATLAS_PATH := "res://assets_local/rmz3_hud/hp_gauge.png"

var player_hp := FeelTuning.MAX_HP
var player_max_hp := FeelTuning.MAX_HP
var boss_hp := 0
var boss_max_hp := 1
var boss_armor := 0
var room_index := 0
var polarity := -1
var boss_active := false
var paused := false
var checkpoint_flash_ticks := 0
var banner_ticks := 0
var banner_text := ""
var telemetry: Dictionary = {}
var show_debug := false
var debug_input_enabled := true
var _hud_atlas: Texture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(HUD_ATLAS_PATH):
		_hud_atlas = ResourceLoader.load(HUD_ATLAS_PATH, "Texture2D") as Texture2D
	queue_redraw()


func _process(_delta: float) -> void:
	if debug_input_enabled and Input.is_action_just_pressed("toggle_debug"):
		show_debug = not show_debug
	checkpoint_flash_ticks = maxi(0, checkpoint_flash_ticks - 1)
	banner_ticks = maxi(0, banner_ticks - 1)
	queue_redraw()


func update_health(current: int, maximum: int) -> void:
	player_hp = current
	player_max_hp = maximum
	queue_redraw()


func update_boss_health(current: int, maximum: int) -> void:
	boss_hp = current
	boss_max_hp = maximum
	queue_redraw()


func update_boss_armor(segments: int) -> void:
	boss_armor = segments
	queue_redraw()


func update_room(index: int) -> void:
	room_index = clampi(index, 0, 2)


func update_polarity(value: int) -> void:
	polarity = 1 if value >= 0 else -1


func update_telemetry(data: Dictionary) -> void:
	telemetry = data


func report_checkpoint() -> void:
	checkpoint_flash_ticks = 48
	show_banner("CHECKPOINT", 48)


func show_banner(text: String, ticks: int = 54) -> void:
	banner_text = text
	banner_ticks = ticks


func set_boss_active(value: bool) -> void:
	boss_active = value
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color(0.91, 0.95, 0.91)
	var muted := Color(0.47, 0.58, 0.60)
	if _hud_atlas != null:
		_draw_original_player_hud()
		if boss_active:
			_draw_original_boss_hud()
	else:
		_draw_fallback_health()

	var loadout := String(telemetry.get("loadout", "A"))
	draw_rect(Rect2(102, 2, 51, 12), Color(0.020, 0.027, 0.038, 0.78), true)
	draw_string(font, Vector2(105, 11), loadout, HORIZONTAL_ALIGNMENT_LEFT, 8, 7, ink)
	_draw_polarity_core(Vector2(122, 8))
	draw_string(font, Vector2(132, 11), "R%d" % (room_index + 1), HORIZONTAL_ALIGNMENT_LEFT, 16, 7, ink)

	if checkpoint_flash_ticks > 0:
		var bright := checkpoint_flash_ticks % 8 < 5
		var color := Color(0.34, 1.0, 0.72, 0.90 if bright else 0.35)
		draw_rect(Rect2(96, 6, 4, 4), color, true)

	if banner_ticks > 0:
		var width := 104.0
		draw_rect(Rect2(68, 25, width, 15), Color(0.020, 0.027, 0.038, 0.88), true)
		draw_rect(Rect2(68, 25, width, 15), Color(0.23, 0.79, 0.68), false, 1.0)
		draw_string(font, Vector2(68, 35), banner_text, HORIZONTAL_ALIGNMENT_CENTER, width, 8, ink)

	if show_debug and not telemetry.is_empty():
		var position: Vector2 = telemetry.get("position", Vector2.ZERO)
		var speed: Vector2 = telemetry.get("velocity", Vector2.ZERO)
		var state_text := String(telemetry.get("state", "-")).to_upper()
		var debug_text := "%s  V%+04d,%+04d  P%03d,%03d" % [state_text, roundi(speed.x), roundi(speed.y), roundi(position.x), roundi(position.y)]
		draw_rect(Rect2(3, 145, 176, 12), Color(0.020, 0.027, 0.038, 0.84), true)
		draw_string(font, Vector2(5, 154), debug_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, muted)

	if paused:
		draw_rect(Rect2(82, 69, 76, 22), Color(0.020, 0.027, 0.038, 0.96), true)
		draw_rect(Rect2(82, 69, 76, 22), Color(0.26, 0.88, 0.74), false, 1.0)
		draw_string(font, Vector2(82, 84), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 76, 9, ink)


func _draw_original_player_hud() -> void:
	var top_y := HUD_LAYOUT.player_top_y(player_max_hp)
	_draw_tile_pair(HUD_LAYOUT.PLAYER_TOP_CAP, Vector2i(HUD_LAYOUT.PLAYER_X, top_y))
	for row: Dictionary in HUD_LAYOUT.player_rows(player_hp, player_max_hp):
		_draw_tile_pair(row["tiles"] as Vector2i, row["position"] as Vector2i)
	for rank_tile: Dictionary in HUD_LAYOUT.player_rank_tiles(4, player_max_hp):
		_draw_hud_tile(int(rank_tile["tile"]), rank_tile["position"] as Vector2i)
	var main_weapon := String(telemetry.get("main_weapon", "saber"))
	var sub_weapon := String(telemetry.get("sub_weapon", "buster"))
	for weapon_row: Dictionary in HUD_LAYOUT.player_weapon_rows(main_weapon, sub_weapon):
		_draw_tile_pair(weapon_row["tiles"] as Vector2i, weapon_row["position"] as Vector2i)


func _draw_original_boss_hud() -> void:
	_draw_tile_pair(HUD_LAYOUT.BOSS_TOP_CAP, Vector2i(HUD_LAYOUT.BOSS_X, HUD_LAYOUT.BOSS_TOP_Y))
	for row: Dictionary in HUD_LAYOUT.boss_rows(boss_hp):
		_draw_tile_pair(row["tiles"] as Vector2i, row["position"] as Vector2i)
	for frame_index in HUD_LAYOUT.BOSS_BOTTOM_FRAME.size():
		_draw_tile_pair(
			HUD_LAYOUT.BOSS_BOTTOM_FRAME[frame_index] as Vector2i,
			Vector2i(HUD_LAYOUT.BOSS_X, 80 + frame_index * 8)
		)
	for armor_index in 4:
		var armor_color := Color("ffff52") if armor_index < boss_armor else Color("525252")
		draw_rect(Rect2(218, 72 - armor_index * 5, 3, 3), Color("080808"), true)
		draw_rect(Rect2(219, 73 - armor_index * 5, 1, 1), armor_color, true)


func _draw_hud_tile(tile_id: int, position: Vector2i) -> void:
	var region := HUD_LAYOUT.tile_region(tile_id)
	draw_texture_rect_region(
		_hud_atlas,
		Rect2(Vector2(position), Vector2(8, 8)),
		Rect2(region),
		Color.WHITE,
		false,
		true
	)


func _draw_tile_pair(tiles: Vector2i, position: Vector2i) -> void:
	_draw_hud_tile(tiles.x, position)
	_draw_hud_tile(tiles.y, position + Vector2i(8, 0))


func _draw_fallback_health() -> void:
	draw_string(ThemeDB.fallback_font, Vector2(4, 11), "ZERO", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("e8f2e8"))
	_draw_meter(Rect2(29, 5, 57, 4), player_hp, player_max_hp, Color(0.22, 0.90, 0.58))
	if boss_active:
		_draw_meter(Rect2(184, 5, 52, 4), boss_hp, boss_max_hp, Color(0.94, 0.34, 0.22))


func _draw_meter(rect: Rect2, value: int, maximum: int, color: Color) -> void:
	draw_rect(rect, Color(0.12, 0.14, 0.17), true)
	var ratio := clampf(float(value) / float(maxi(1, maximum)), 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), color, true)


func _draw_polarity_core(center: Vector2) -> void:
	var field := Color(0.94, 0.25, 0.25) if polarity > 0 else Color(0.22, 0.67, 0.98)
	draw_circle(center, 6.0, Color(0.025, 0.034, 0.046))
	draw_circle(center, 4.0, field)
	draw_line(center + Vector2(-2, 0), center + Vector2(2, 0), Color.WHITE, 1.0, false)
	if polarity > 0:
		draw_line(center + Vector2(0, -2), center + Vector2(0, 2), Color.WHITE, 1.0, false)
