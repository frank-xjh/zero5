extends SceneTree

const OUTPUT_ROOT := "res://assets_local/zero_mmz3/frames"
const CANVAS_SIZE := Vector2i(96, 96)
const PIVOT := Vector2i(50, 72)
const EFFECT_CANVAS_SIZE := Vector2i(160, 128)
const EFFECT_PIVOT := Vector2i(80, 96)
const TRANSPARENT_KEY := Color8(74, 148, 148)

const FRAME_SETS := [
	{"name": "buster_idle", "relative": "zero/buster/buster"},
	{"name": "buster_run", "relative": "zero/buster/run"},
	{"name": "buster_dash", "relative": "zero/buster/dash"},
	{"name": "buster_air", "relative": "zero/buster/air"},
	{"name": "buster_wall", "relative": "zero/buster/wall"},
	{"name": "saber_run_1", "relative": "zero/saber/run/1"},
	{"name": "saber_run_2", "relative": "zero/saber/run/2"},
	{"name": "saber_1_effect", "relative": "weapon/triple_slash_1", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_2_effect", "relative": "weapon/triple_slash_2", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_3_effect", "relative": "weapon/triple_slash_3", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_walk_effect", "relative": "weapon/saber_walk", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_dash_effect", "relative": "weapon/saber_dash", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_charge_effect", "relative": "weapon/charge_saber_94", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_air_effect", "relative": "weapon/saber_98", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_wall_effect", "relative": "weapon/charge_saber_air_101", "transparent_key": Color8(0, 0, 0)},
	{"name": "saber_1", "relative": "zero/saber/triple_slash/1"},
	{"name": "saber_2", "relative": "zero/saber/triple_slash/2"},
	{"name": "saber_3", "relative": "zero/saber/triple_slash/3"},
	{"name": "saber_dash", "relative": "zero/saber/dash"},
	{"name": "saber_air", "relative": "zero/saber/air"},
	{"name": "saber_charge", "relative": "zero/saber/charge"},
]


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var source_root := ProjectSettings.globalize_path("res://../assets_local/capcom_reference/zero_mmz3/rmz3_dynamic")
	if not arguments.is_empty():
		source_root = arguments[0]
	if DirAccess.dir_exists_absolute(source_root.path_join("sprites/dynamic")):
		source_root = source_root.path_join("sprites/dynamic")
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_ROOT)
	var error := DirAccess.make_dir_recursive_absolute(output_absolute)
	if error != OK:
		push_error("Cannot create output directory: %s" % output_absolute)
		quit(1)
		return

	var rendered := 0
	for frame_set: Dictionary in FRAME_SETS:
		var source_directory := source_root.path_join(String(frame_set["relative"]))
		var transparent_key: Color = frame_set.get("transparent_key", TRANSPARENT_KEY)
		var count := _render_set(String(frame_set["name"]), source_directory, output_absolute, transparent_key)
		if count < 0:
			quit(1)
			return
		rendered += count
	print("Rendered %d exact RMZ3 weapon metasprites to %s" % [rendered, output_absolute])
	quit(0)


func _render_set(output_name: String, source_directory: String, output_directory: String, transparent_key: Color) -> int:
	var metadata_path := source_directory.path_join("metasprite.json")
	var metadata_file := FileAccess.open(metadata_path, FileAccess.READ)
	if metadata_file == null:
		push_error("Missing metasprite metadata: %s" % metadata_path)
		return -1
	var parsed: Variant = JSON.parse_string(metadata_file.get_as_text())
	if not parsed is Dictionary or not parsed.has("data"):
		push_error("Invalid metasprite metadata: %s" % metadata_path)
		return -1
	var frames: Array = parsed["data"]
	var canvas_size := EFFECT_CANVAS_SIZE if output_name.ends_with("_effect") else CANVAS_SIZE
	var sprite_pivot := EFFECT_PIVOT if output_name.ends_with("_effect") else PIVOT
	var sheet_cache: Dictionary = {}
	for frame_index in frames.size():
		var frame: Dictionary = frames[frame_index]
		var sheet_index := int(frame["sheetIdx"])
		if not sheet_cache.has(sheet_index):
			var sheet_path := source_directory.path_join("sheet/%d.png" % sheet_index)
			var sheet := Image.load_from_file(sheet_path)
			if sheet == null or sheet.is_empty():
				push_error("Cannot load metasprite sheet: %s" % sheet_path)
				return -1
			sheet.convert(Image.FORMAT_RGBA8)
			_key_transparency(sheet, transparent_key)
			sheet_cache[sheet_index] = sheet
		var canvas := Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0, 0, 0, 0))
		var subsprites: Array = frame["subsprites"]
		for reverse_index in range(subsprites.size() - 1, -1, -1):
			var subsprite: Dictionary = subsprites[reverse_index]
			_render_subsprite(canvas, sheet_cache[sheet_index] as Image, subsprite, sprite_pivot)
		var output_path := output_directory.path_join("%s_%02d.png" % [output_name, frame_index])
		var save_error := canvas.save_png(output_path)
		if save_error != OK:
			push_error("Cannot save rendered frame: %s" % output_path)
			return -1
	return frames.size()


func _render_subsprite(canvas: Image, sheet: Image, data: Dictionary, sprite_pivot: Vector2i) -> void:
	var sprite_size := Vector2i(int(data["size"][0]), int(data["size"][1]))
	var object_image := Image.create_empty(sprite_size.x, sprite_size.y, false, Image.FORMAT_RGBA8)
	object_image.fill(Color(0, 0, 0, 0))
	var source_tiles_wide := sheet.get_width() / 8
	var object_tiles_wide := sprite_size.x / 8
	var object_tiles_high := sprite_size.y / 8
	var first_tile := int(data["tileNum"])
	for tile_y in object_tiles_high:
		for tile_x in object_tiles_wide:
			var tile_index := first_tile + tile_y * object_tiles_wide + tile_x
			var source_tile := Vector2i(tile_index % source_tiles_wide, tile_index / source_tiles_wide)
			object_image.blit_rect(sheet, Rect2i(source_tile * 8, Vector2i(8, 8)), Vector2i(tile_x, tile_y) * 8)
	if bool(data.get("xflip", false)):
		object_image.flip_x()
	if bool(data.get("yflip", false)):
		object_image.flip_y()
	var destination := sprite_pivot + Vector2i(int(data["x"]), int(data["y"]))
	canvas.blend_rect(object_image, Rect2i(Vector2i.ZERO, sprite_size), destination)


func _key_transparency(image: Image, transparent_key: Color) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.is_equal_approx(transparent_key):
				image.set_pixel(x, y, Color(color.r, color.g, color.b, 0.0))
