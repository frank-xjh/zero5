extends SceneTree

const HUD_LAYOUT := preload("res://scripts/rmz_hud_gauge_layout.gd")
const HUD_ATLAS_PATH := "res://assets_local/rmz3_hud/hp_gauge.png"

var failures := 0


class BossDrawSpy:
	extends FerricHud

	var boss_draw_calls := 0


	func _draw_original_boss_hud() -> void:
		boss_draw_calls += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_tile_regions()
	_test_player_rows()
	_test_player_base_height()
	_test_martina_second_layer()
	_test_boss_stocks_and_positions()
	_test_transparent_atlas()
	await _test_ferric_hud_api_and_boss_visibility()

	if failures == 0:
		print("RMZ3_HUD_TEST: PASS")
		quit(0)
	else:
		push_error("RMZ3_HUD_TEST: %d failure(s)" % failures)
		quit(1)


func _test_tile_regions() -> void:
	_check_rect(HUD_LAYOUT.tile_region(0), Rect2i(0, 0, 8, 8), "tile 0 starts at the atlas origin")
	_check_rect(HUD_LAYOUT.tile_region(1), Rect2i(8, 0, 8, 8), "tile 1 occupies the second atlas column")
	_check_rect(HUD_LAYOUT.tile_region(2), Rect2i(0, 8, 8, 8), "tile 2 wraps to the next atlas row")
	_check_rect(HUD_LAYOUT.tile_region(3), Rect2i(8, 8, 8, 8), "tile 3 keeps the odd-column offset")
	_check_rect(HUD_LAYOUT.tile_region(160), Rect2i(0, 640, 8, 8), "partial player tile 160 addresses the original HUD atlas")
	_check_rect(HUD_LAYOUT.tile_region(169), Rect2i(8, 672, 8, 8), "second-stock boss tile 169 remains inside the atlas")


func _test_player_rows() -> void:
	var cases := [
		{"hp": 0, "fills": [0, 0, 0, 0], "bottom_tiles": Vector2i(160, 161)},
		{"hp": 1, "fills": [1, 0, 0, 0], "bottom_tiles": Vector2i(128, 129)},
		{"hp": 3, "fills": [3, 0, 0, 0], "bottom_tiles": Vector2i(64, 65)},
		{"hp": 4, "fills": [4, 0, 0, 0], "bottom_tiles": Vector2i(32, 33)},
		{"hp": 16, "fills": [4, 4, 4, 4], "bottom_tiles": Vector2i(32, 33)},
	]
	for test_case: Dictionary in cases:
		var hp := int(test_case["hp"])
		var rows: Array[Dictionary] = HUD_LAYOUT.player_rows(hp, 16)
		_check(rows.size() == 4, "player %d/16 uses four original four-HP rows" % hp)
		_check(_row_fills(rows) == test_case["fills"], "player %d/16 assigns the expected per-row fills" % hp)
		_check(rows[0]["tiles"] == test_case["bottom_tiles"], "player %d/16 selects the expected bottom tile pair" % hp)
		_check(not bool(rows[0]["second_layer"]), "player %d/16 stays on the base HP palette" % hp)
		_check_player_positions(rows, "player %d/16" % hp)


func _test_player_base_height() -> void:
	_check(HUD_LAYOUT.player_segment_count(1) == 1, "a one-HP base maximum still reserves one segment")
	_check(HUD_LAYOUT.player_segment_count(16) == 4, "the original 16-HP base maximum uses four segments")
	_check(HUD_LAYOUT.player_segment_count(20) == 5, "one Nurse upgrade extends the base gauge by one segment")
	_check(HUD_LAYOUT.player_segment_count(32) == 8, "the maximum non-Martina base gauge uses eight segments")
	_check(HUD_LAYOUT.player_segment_count(64) == 8, "base gauge height is capped at eight segments")
	_check(HUD_LAYOUT.player_top_y(16) == 40, "the 16-HP player top cap is fixed at y=40")
	_check(HUD_LAYOUT.player_top_y(20) == 32, "the 20-HP player top cap rises by one tile")
	_check(HUD_LAYOUT.player_top_y(32) == 8, "the 32-HP player top cap reaches the original y=8 ceiling")
	_check(HUD_LAYOUT.PLAYER_TOP_CAP == Vector2i(0, 1), "player gauge keeps the original top-cap tile pair")


func _test_martina_second_layer() -> void:
	var base_full: Array[Dictionary] = HUD_LAYOUT.player_rows(16, 16, true)
	_check(base_full[0]["tiles"] == Vector2i(32, 33) and not bool(base_full[0]["second_layer"]), "Martina keeps the base layer through 16 HP")

	var second_start: Array[Dictionary] = HUD_LAYOUT.player_rows(17, 16, true)
	_check(_row_fills(second_start) == [1, 0, 0, 0], "Martina 17/32 restarts visible fill at one HP")
	_check(second_start[0]["tiles"] == Vector2i(130, 131), "Martina partial HP uses the blended second-layer tile pair")
	_check(second_start[1]["tiles"] == Vector2i(162, 163), "Martina empty rows retain the full base layer below the overlay")
	_check(_all_rows_use_layer(second_start, true), "Martina marks every visible row as second-layer composition")

	var second_full: Array[Dictionary] = HUD_LAYOUT.player_rows(32, 16, true)
	_check(_row_fills(second_full) == [4, 4, 4, 4], "Martina 32/32 fills the full second layer")
	_check(second_full[0]["tiles"] == Vector2i(34, 35), "Martina full HP uses the solid second-layer pair")


func _test_boss_stocks_and_positions() -> void:
	var cases := [
		{"hp": 0, "stock": 0, "visible": 0, "bottom_tiles": Vector2i(164, 165)},
		{"hp": 1, "stock": 0, "visible": 1, "bottom_tiles": Vector2i(132, 133)},
		{"hp": 31, "stock": 0, "visible": 31, "bottom_tiles": Vector2i(36, 37)},
		{"hp": 32, "stock": 0, "visible": 32, "bottom_tiles": Vector2i(36, 37)},
		{"hp": 33, "stock": 1, "visible": 1, "bottom_tiles": Vector2i(134, 135)},
		{"hp": 64, "stock": 1, "visible": 32, "bottom_tiles": Vector2i(38, 39)},
		{"hp": 65, "stock": 2, "visible": 1, "bottom_tiles": Vector2i(136, 137)},
		{"hp": 96, "stock": 2, "visible": 32, "bottom_tiles": Vector2i(40, 41)},
	]
	for test_case: Dictionary in cases:
		var hp := int(test_case["hp"])
		var expected_stock := int(test_case["stock"])
		var expected_visible := int(test_case["visible"])
		var rows: Array[Dictionary] = HUD_LAYOUT.boss_rows(hp)
		_check(HUD_LAYOUT.boss_stock(hp) == expected_stock, "boss %d HP selects stock %d" % [hp, expected_stock])
		_check(HUD_LAYOUT.boss_visible_hp(hp) == expected_visible, "boss %d HP exposes %d HP in the active stock" % [hp, expected_visible])
		_check(rows.size() == 8 and _sum_row_fills(rows) == expected_visible, "boss %d HP maps to eight rows with the expected total fill" % hp)
		_check(rows[0]["tiles"] == test_case["bottom_tiles"], "boss %d HP selects the expected stock-colored bottom pair" % hp)
		_check(_all_rows_have_stock(rows, expected_stock), "boss %d HP applies one stock palette to every row" % hp)
		_check_boss_positions(rows, "boss %d HP" % hp)

	_check(HUD_LAYOUT.BOSS_TOP_CAP == Vector2i(2, 3), "boss gauge keeps the original top-cap tile pair")
	_check(HUD_LAYOUT.BOSS_BOTTOM_FRAME == [Vector2i(75, 76), Vector2i(107, 108)], "boss gauge keeps both original bottom-frame pairs")
	_check(HUD_LAYOUT.BOSS_X == 224 and HUD_LAYOUT.BOSS_TOP_Y == 8, "boss gauge is fixed to the original right-side origin")


func _test_transparent_atlas() -> void:
	_check(ResourceLoader.exists(HUD_ATLAS_PATH), "transparent RMZ3 HUD atlas is registered as a Godot resource")
	var atlas := ResourceLoader.load(HUD_ATLAS_PATH, "Texture2D") as Texture2D
	_check(atlas != null, "transparent RMZ3 HUD atlas loads as Texture2D")
	if atlas != null:
		_check(atlas.get_size() == Vector2(16, 760), "HUD atlas preserves the original 16x760 tile strip")

	var source_image := Image.new()
	var load_error := source_image.load(ProjectSettings.globalize_path(HUD_ATLAS_PATH))
	_check(load_error == OK, "HUD source PNG can be decoded independently of its Godot import")
	if load_error != OK:
		return
	var found_transparent_black := false
	var found_opaque_dark := false
	var found_opaque_black := false
	for y in source_image.get_height():
		for x in source_image.get_width():
			var pixel := source_image.get_pixel(x, y)
			if pixel.r8 == 0 and pixel.g8 == 0 and pixel.b8 == 0:
				if pixel.a8 == 0:
					found_transparent_black = true
				else:
					found_opaque_black = true
			if pixel.r8 == 8 and pixel.g8 == 8 and pixel.b8 == 8 and pixel.a8 == 255:
				found_opaque_dark = true
	_check(found_transparent_black and not found_opaque_black, "source #000000 pixels become alpha 0 instead of an opaque matte")
	_check(found_opaque_dark, "source #080808 outline pixels remain opaque after black-key transparency")


func _test_ferric_hud_api_and_boss_visibility() -> void:
	var hud := BossDrawSpy.new()
	root.add_child(hud)
	await process_frame
	await process_frame
	_check(hud.anchor_left == 0.0 and hud.anchor_top == 0.0 and hud.anchor_right == 1.0 and hud.anchor_bottom == 1.0, "FerricHud anchors itself to the complete game viewport")
	_check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.process_mode == Node.PROCESS_MODE_ALWAYS, "FerricHud remains non-interactive and always processing")
	_check(hud._hud_atlas != null, "FerricHud loads the transparent RMZ3 atlas during ready")

	hud.update_health(7, 20)
	_check(hud.player_hp == 7 and hud.player_max_hp == 20, "update_health stores current and maximum player HP")
	hud.update_boss_health(65, 96)
	_check(hud.boss_hp == 65 and hud.boss_max_hp == 96, "update_boss_health stores multi-stock boss HP")
	hud.update_boss_armor(3)
	_check(hud.boss_armor == 3, "update_boss_armor stores the visible plate count")
	hud.update_room(-5)
	_check(hud.room_index == 0, "update_room clamps below the three-room range")
	hud.update_room(9)
	_check(hud.room_index == 2, "update_room clamps above the three-room range")
	hud.update_polarity(0)
	_check(hud.polarity == 1, "zero polarity input resolves to the positive display")
	hud.update_polarity(-8)
	_check(hud.polarity == -1, "negative polarity input resolves to the negative display")
	var telemetry := {"loadout": "B", "main_weapon": "buster", "sub_weapon": "saber"}
	hud.update_telemetry(telemetry)
	_check(hud.telemetry == telemetry, "update_telemetry replaces the HUD data snapshot")
	hud.report_checkpoint()
	_check(hud.checkpoint_flash_ticks == 48 and hud.banner_ticks == 48 and hud.banner_text == "CHECKPOINT", "report_checkpoint starts both original-length HUD notices")
	hud.show_banner("READY", 12)
	_check(hud.banner_text == "READY" and hud.banner_ticks == 12, "show_banner accepts custom copy and duration")

	_check(not hud.boss_active and hud.boss_draw_calls == 0, "boss gauge starts hidden and is omitted from initial drawing")
	hud.set_boss_active(true)
	await process_frame
	await process_frame
	_check(hud.boss_active and hud.boss_draw_calls > 0, "set_boss_active(true) makes the original boss gauge draw")
	var visible_draw_calls := hud.boss_draw_calls
	hud.set_boss_active(false)
	await process_frame
	await process_frame
	_check(not hud.boss_active and hud.boss_draw_calls == visible_draw_calls, "set_boss_active(false) removes the boss gauge from subsequent draws")

	hud.queue_free()
	await process_frame


func _row_fills(rows: Array[Dictionary]) -> Array:
	var fills := []
	for row: Dictionary in rows:
		fills.append(int(row["fill"]))
	return fills


func _sum_row_fills(rows: Array[Dictionary]) -> int:
	var total := 0
	for row: Dictionary in rows:
		total += int(row["fill"])
	return total


func _all_rows_use_layer(rows: Array[Dictionary], expected: bool) -> bool:
	for row: Dictionary in rows:
		if bool(row["second_layer"]) != expected:
			return false
	return true


func _all_rows_have_stock(rows: Array[Dictionary], expected: int) -> bool:
	for row: Dictionary in rows:
		if int(row["stock"]) != expected:
			return false
	return true


func _check_player_positions(rows: Array[Dictionary], label: String) -> void:
	for row_index in rows.size():
		var expected := Vector2i(0, 72 - row_index * 8)
		_check(rows[row_index]["position"] == expected, "%s row %d stays at %s" % [label, row_index, expected])


func _check_boss_positions(rows: Array[Dictionary], label: String) -> void:
	for row_index in rows.size():
		var expected := Vector2i(224, 72 - row_index * 8)
		_check(rows[row_index]["position"] == expected, "%s row %d stays at %s" % [label, row_index, expected])


func _check_rect(actual: Rect2i, expected: Rect2i, label: String) -> void:
	_check(actual == expected, "%s (actual %s)" % [label, actual])


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
