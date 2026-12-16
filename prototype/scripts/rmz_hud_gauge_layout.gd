class_name RmzHudGaugeLayout
extends RefCounted

const TILE_SIZE := Vector2i(8, 8)

const PLAYER_X := 0
const PLAYER_BOTTOM_SEGMENT_Y := 72
const PLAYER_RANK_X := 16
const PLAYER_WEAPON_TOP_Y := 80

const BOSS_X := 224
const BOSS_TOP_Y := 8
const BOSS_BOTTOM_SEGMENT_Y := 72
const BOSS_SEGMENT_COUNT := 8
const BOSS_STOCK_HP := 32

const PLAYER_TOP_CAP := Vector2i(0, 1)
const BOSS_TOP_CAP := Vector2i(2, 3)
const BOSS_BOTTOM_FRAME := [Vector2i(75, 76), Vector2i(107, 108)]

const WEAPON_INDEX := {
	"buster": 0,
	"saber": 1,
	"rod": 2,
	"shield": 3,
}


static func tile_region(tile_id: int) -> Rect2i:
	return Rect2i((tile_id % 2) * 8, (tile_id / 2 as int) * 8, 8, 8)


static func player_top_y(maximum: int) -> int:
	return PLAYER_BOTTOM_SEGMENT_Y - player_segment_count(maximum) * TILE_SIZE.y


static func player_segment_count(maximum: int) -> int:
	return clampi(ceili(float(maxi(1, maximum)) / 4.0), 1, 8)


static func player_rows(current: int, maximum: int, double_hp_layer := false) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var safe_maximum := maxi(1, maximum)
	var safe_current := clampi(current, 0, safe_maximum * (2 if double_hp_layer else 1))
	var drawing_second_layer := double_hp_layer and safe_current > safe_maximum
	var visible_hp := safe_current - safe_maximum if drawing_second_layer else safe_current
	for row_index in player_segment_count(maximum):
		var fill := clampi(visible_hp - row_index * 4, 0, 4)
		rows.append({
			"position": Vector2i(PLAYER_X, PLAYER_BOTTOM_SEGMENT_Y - row_index * TILE_SIZE.y),
			"tiles": _player_pair(fill, drawing_second_layer),
			"fill": fill,
			"second_layer": drawing_second_layer,
		})
	return rows


static func boss_stock(current: int) -> int:
	if current > BOSS_STOCK_HP * 2:
		return 2
	if current > BOSS_STOCK_HP:
		return 1
	return 0


static func boss_visible_hp(current: int) -> int:
	var stock := boss_stock(current)
	return clampi(current - stock * BOSS_STOCK_HP, 0, BOSS_STOCK_HP)


static func boss_rows(current: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stock := boss_stock(maxi(0, current))
	var visible_hp := boss_visible_hp(maxi(0, current))
	for row_index in BOSS_SEGMENT_COUNT:
		var fill := clampi(visible_hp - row_index * 4, 0, 4)
		rows.append({
			"position": Vector2i(BOSS_X, BOSS_BOTTOM_SEGMENT_Y - row_index * TILE_SIZE.y),
			"tiles": _boss_pair(fill, stock),
			"fill": fill,
			"stock": stock,
		})
	return rows


static func player_rank_tiles(rank_index: int, maximum: int = 16) -> Array[Dictionary]:
	var top_y := player_top_y(maximum)
	return [
		{"position": Vector2i(PLAYER_RANK_X, top_y), "tile": 42},
		{"position": Vector2i(PLAYER_RANK_X, top_y + 8), "tile": 4 + clampi(rank_index, 0, 6)},
		{"position": Vector2i(PLAYER_RANK_X, top_y + 16), "tile": 74},
	]


static func player_weapon_rows(main_weapon: String, sub_weapon: String) -> Array[Dictionary]:
	var main_index := int(WEAPON_INDEX.get(main_weapon.to_lower(), 1))
	var sub_index := int(WEAPON_INDEX.get(sub_weapon.to_lower(), 0))
	var rows: Array[Dictionary] = [
		{"position": Vector2i(0, PLAYER_WEAPON_TOP_Y), "tiles": Vector2i(11, 12)},
		{"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 8), "tiles": Vector2i(43, 44)},
	]
	if main_index == sub_index:
		rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 16), "tiles": Vector2i(13 + main_index * 2, 14 + main_index * 2)})
		rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 24), "tiles": Vector2i(45 + main_index * 2, 46 + main_index * 2)})
		return rows
	rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 16), "tiles": Vector2i(13 + main_index * 2, 14 + main_index * 2)})
	rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 24), "tiles": Vector2i(77 + main_index * 2, 78 + main_index * 2)})
	rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 32), "tiles": Vector2i(13 + sub_index * 2, 14 + sub_index * 2)})
	rows.append({"position": Vector2i(0, PLAYER_WEAPON_TOP_Y + 40), "tiles": Vector2i(45 + sub_index * 2, 46 + sub_index * 2)})
	return rows


static func _player_pair(fill: int, double_hp_layer: bool) -> Vector2i:
	var layer_offset := 2 if double_hp_layer else 0
	if fill >= 4:
		return Vector2i(32 + layer_offset, 33 + layer_offset)
	var first_tile := 160 - clampi(fill, 0, 3) * 32 + layer_offset
	return Vector2i(first_tile, first_tile + 1)


static func _boss_pair(fill: int, stock: int) -> Vector2i:
	var stock_offset := clampi(stock, 0, 2) * 2
	if fill >= 4:
		return Vector2i(36 + stock_offset, 37 + stock_offset)
	var first_tile := 164 - clampi(fill, 0, 3) * 32 + stock_offset
	return Vector2i(first_tile, first_tile + 1)
