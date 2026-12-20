extends Control

const HUD_LAYOUT := preload("res://scripts/rmz_hud_gauge_layout.gd")
const HUD_ATLAS_PATH := "res://assets_local/rmz3_hud/hp_gauge.png"

var player_hp := FeelTuning.MAX_HP
var player_max_hp := FeelTuning.MAX_HP
var boss_hp := 0
var boss_max_hp := 1
var boss_armor := -1
var boss_active := false
var main_weapon := "saber"
var sub_weapon := "buster"
var _hud_atlas: Texture2D


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(HUD_ATLAS_PATH):
		_hud_atlas = ResourceLoader.load(HUD_ATLAS_PATH, "Texture2D") as Texture2D
		if _hud_atlas != null and _hud_atlas.get_size() != Vector2(16, 760):
			_hud_atlas = null


# Snapshot values in the view phase. Never retain actors across retries or door scrolls.
func present(player: FeelPlayer, enemy_hp := -1, enemy_max := 0, armor := -1) -> void:
	var primary := player.equipped_weapon("main")
	var secondary := player.equipped_weapon("sub")
	var active := enemy_hp >= 0
	if player_hp == player.hp and main_weapon == primary and sub_weapon == secondary \
			and boss_active == active and boss_hp == maxi(0, enemy_hp) \
			and boss_max_hp == enemy_max and boss_armor == armor:
		return
	player_hp = player.hp
	main_weapon = primary
	sub_weapon = secondary
	boss_active = active
	boss_hp = maxi(0, enemy_hp)
	boss_max_hp = enemy_max
	boss_armor = armor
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


func set_boss_active(value: bool) -> void:
	boss_active = value
	queue_redraw()


func _draw() -> void:
	if _hud_atlas != null:
		_draw_original_player_hud()
		if boss_active:
			_draw_original_boss_hud()
	else:
		_draw_fallback_health()

	if boss_active and boss_armor >= 0:
		_draw_armor()


func _draw_original_player_hud() -> void:
	var top_y := HUD_LAYOUT.player_top_y(player_max_hp)
	_draw_tile_pair(HUD_LAYOUT.PLAYER_TOP_CAP, Vector2i(HUD_LAYOUT.PLAYER_X, top_y))
	for row: Dictionary in HUD_LAYOUT.player_rows(player_hp, player_max_hp):
		_draw_tile_pair(row["tiles"] as Vector2i, row["position"] as Vector2i)
	for rank_tile: Dictionary in HUD_LAYOUT.player_rank_tiles(4, player_max_hp):
		_draw_hud_tile(int(rank_tile["tile"]), rank_tile["position"] as Vector2i)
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


func _draw_armor() -> void:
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


# Portable builds omit the local atlas. Keep the same HP units and stock colors.
func _draw_fallback_health() -> void:
	_draw_meter(HUD_LAYOUT.PLAYER_X, player_hp, player_max_hp, Color("62ff83"))
	if boss_active:
		var colors := [Color("ffff52"), Color("62ff83"), Color.WHITE]
		var stock := HUD_LAYOUT.boss_stock(boss_hp)
		var under := Color("080808") if stock == 0 else Color(colors[stock - 1])
		_draw_meter(HUD_LAYOUT.BOSS_X, HUD_LAYOUT.boss_visible_hp(boss_hp),
				HUD_LAYOUT.BOSS_STOCK_HP, colors[stock], under)


func _draw_meter(x: int, hp: int, capacity: int, fill: Color, under := Color("080808")) -> void:
	var bottom := HUD_LAYOUT.PLAYER_BOTTOM_SEGMENT_Y + HUD_LAYOUT.TILE_SIZE.y
	var frame := Rect2(x + 4, bottom - capacity * 2 - 2, 8, capacity * 2 + 4)
	draw_rect(frame, Color("080808"))
	draw_rect(frame, Color("dce9f1"), false, 1)
	for point in capacity:
		draw_rect(Rect2(x + 5, bottom - 2 - point * 2, 6, 1), fill if point < hp else under)
