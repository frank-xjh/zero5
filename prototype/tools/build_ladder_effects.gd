extends SceneTree
const CANVAS_SIZE := Vector2i(96, 96)
const PIVOT := Vector2i(50, 72)
const EFFECT_CANVAS_SIZE := Vector2i(160, 128)
const EFFECT_PIVOT := Vector2i(80, 96)
const OUTPUT := "res://assets_local/zero_mmz3/ladder_effects"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var source := args[0] if not args.is_empty() else "/tmp/rmz3-src/sprites/dynamic/weapon/saber_102"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var count := _render_set("ladder_effect", source, ProjectSettings.globalize_path(OUTPUT), Color.BLACK)
	if count < 0:
		quit(1)
		return
	var sequence: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("sequence.json")))
	for sub in 2:
		var motion := RmzSpriteMotion.new()
		motion.resource_id = &"saber_ladder" if sub == 0 else &"saber_ladder_charge"
		motion.motion_id = 102
		motion.source_motion = "DM102_SABER"
		motion.source_submotion = sub
		motion.source_set = "ladder_effect"
		motion.source_manifest_sha256 = FileAccess.get_sha256(source.path_join("metasprite.json"))
		motion.pivot = EFFECT_PIVOT
		motion.display_delay_ticks = 2 if sub == 0 else 0
		for index in count:
			var image := Image.load_from_file(OUTPUT.path_join("ladder_effect_%02d.png" % index))
			motion.frames.append(ImageTexture.create_from_image(image))
		for command: Dictionary in sequence.data[sub]:
			if int(command.duration) == 255:
				break
			for tick in int(command.duration):
				motion.tick_track.append(int(command.frameIdx))
		assert(motion.validate())
		assert(ResourceSaver.save(motion, OUTPUT.path_join(String(motion.resource_id) + ".res"), ResourceSaver.FLAG_COMPRESS) == OK)
	print("Ladder effects generated: ", count, " frames, 2 motions")
	quit()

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
