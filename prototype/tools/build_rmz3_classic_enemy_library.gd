extends SceneTree

const SOURCE_ROOT := "res://assets_local/rmz3_world/actors/static/enemy"
const OUTPUT_ROOT := "res://assets_local/rmz3_classic_enemies"
const WORLD_CATALOG_SHA256 := "fab1ff5d02306f05db66a4b2298aa7e59696b1f175dcb8f1399c06751147fa7c"
const PADDING := 8
const ACTORS := [
	{"id": "pantheon_hunter", "display_name": "Pantheon Hunter", "source_facing": -1},
	{"id": "mettaur", "display_name": "Mettaur", "source_facing": -1},
	{"id": "batring", "display_name": "Batring", "source_facing": -1},
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := String(args[0]) if not args.is_empty() else "render"
	var result := OK
	if phase == "render":
		result = _render_frames()
	elif phase == "resources":
		result = _build_resources()
	else:
		push_error("Expected phase 'render' or 'resources', got '%s'" % phase)
		result = ERR_INVALID_PARAMETER
	quit(0 if result == OK else 1)


func _render_frames() -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_ROOT))
	for actor_index in ACTORS.size():
		var actor: Dictionary = ACTORS[actor_index]
		var actor_id := String(actor["id"])
		var source_path := SOURCE_ROOT + "/" + actor_id
		var metasprite := _read_json(source_path + "/metasprite.json")
		var sequence := _read_json(source_path + "/sequence.json")
		if metasprite.is_empty() or sequence.is_empty():
			return ERR_FILE_CORRUPT
		var source_image := Image.load_from_file(ProjectSettings.globalize_path(source_path + "/sheet.png"))
		if source_image == null or source_image.is_empty():
			push_error("Cannot load sheet for %s" % actor_id)
			return ERR_FILE_CANT_READ
		var frames: Array = metasprite.get("data", [])
		var bounds := _calculate_bounds(frames)
		var canvas_size := Vector2i(
			_round_to_tile(int(bounds["max_x"]) - int(bounds["min_x"]) + PADDING * 2),
			_round_to_tile(int(bounds["max_y"]) - int(bounds["min_y"]) + PADDING * 2)
		)
		var pivot := Vector2i(PADDING - int(bounds["min_x"]), PADDING - int(bounds["min_y"]))
		var frame_root := OUTPUT_ROOT + "/" + actor_id + "/frames"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(frame_root))
		for frame_index in frames.size():
			var rendered := _render_frame(frames[frame_index], source_image, canvas_size, pivot)
			var frame_path := "%s/frame_%03d.png" % [frame_root, frame_index]
			var save_error := rendered.save_png(ProjectSettings.globalize_path(frame_path))
			if save_error != OK:
				push_error("Cannot save %s" % frame_path)
				return save_error
		var definition := {
			"schema": "rmz3-classic-enemy-definition/v1",
			"actor_id": actor_id,
			"display_name": String(actor["display_name"]),
			"actor_index": actor_index,
			"source_directory": source_path,
			"source_facing": int(actor["source_facing"]),
			"canvas": {"width": canvas_size.x, "height": canvas_size.y},
			"pivot": {"x": pivot.x, "y": pivot.y},
			"frame_count": frames.size(),
			"submotion_count": (sequence.get("data", []) as Array).size(),
		}
		_write_json(OUTPUT_ROOT + "/" + actor_id + "/definition.json", definition)
	print("Rendered classic enemy frames; run editor import, then phase 'resources'")
	return OK


func _build_resources() -> Error:
	var catalog_actors: Array[Dictionary] = []
	var total_resources := 0
	for actor_index in ACTORS.size():
		var actor: Dictionary = ACTORS[actor_index]
		var actor_id := String(actor["id"])
		var source_path := SOURCE_ROOT + "/" + actor_id
		var definition := _read_json(OUTPUT_ROOT + "/" + actor_id + "/definition.json")
		var metasprite := _read_json(source_path + "/metasprite.json")
		var sequence := _read_json(source_path + "/sequence.json")
		if definition.is_empty() or metasprite.is_empty() or sequence.is_empty():
			return ERR_FILE_CORRUPT
		var textures: Array[Texture2D] = []
		for frame_index in int(definition["frame_count"]):
			var texture := load("%s/%s/frames/frame_%03d.png" % [OUTPUT_ROOT, actor_id, frame_index]) as Texture2D
			if texture == null:
				push_error("Frame import missing for %s frame %d" % [actor_id, frame_index])
				return ERR_FILE_CANT_READ
			textures.append(texture)
		var submotion_entries: Array[Dictionary] = []
		var sequences: Array = sequence.get("data", [])
		var resource_root := OUTPUT_ROOT + "/" + actor_id + "/resources"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(resource_root))
		for submotion in sequences.size():
			var expanded := _expand_sequence(sequences[submotion])
			var motion := RmzSpriteMotion.new()
			motion.resource_id = StringName("enemy_%s_sub_%02d" % [actor_id, submotion])
			motion.motion_id = actor_index
			motion.source_motion = String(sequence.get("label", actor_id))
			motion.source_submotion = submotion
			motion.source_set = "enemy/" + actor_id
			motion.source_manifest_sha256 = WORLD_CATALOG_SHA256
			motion.frames = textures
			motion.tick_track = expanded["track"]
			motion.pivot = Vector2i(int(definition["pivot"]["x"]), int(definition["pivot"]["y"]))
			motion.source_facing = int(definition["source_facing"])
			motion.loop_start_tick = int(expanded["loop_start_tick"])
			var resource_path := "%s/submotion_%02d.tres" % [resource_root, submotion]
			var save_error := ResourceSaver.save(motion, resource_path)
			if save_error != OK:
				push_error("Cannot save %s" % resource_path)
				return save_error
			submotion_entries.append({
				"submotion": submotion,
				"duration_ticks": motion.tick_track.size(),
				"loop_start_tick": motion.loop_start_tick,
				"resource": resource_path,
			})
			total_resources += 1
		catalog_actors.append({
			"actor_index": actor_index,
			"actor_id": actor_id,
			"display_name": String(actor["display_name"]),
			"frame_count": int(definition["frame_count"]),
			"submotion_count": sequences.size(),
			"pivot": definition["pivot"],
			"canvas": definition["canvas"],
			"source_facing": int(definition["source_facing"]),
			"submotions": submotion_entries,
		})
	_write_json(OUTPUT_ROOT + "/catalog.json", {
		"schema": "rmz3-classic-enemy-library/v1",
		"source_catalog_sha256": WORLD_CATALOG_SHA256,
		"actor_count": catalog_actors.size(),
		"resource_count": total_resources,
		"actors": catalog_actors,
	})
	print("Generated %d classic enemy motion Resources" % total_resources)
	return OK


func _calculate_bounds(frames: Array) -> Dictionary:
	var min_x := 0
	var min_y := 0
	var max_x := 0
	var max_y := 0
	for frame_variant: Variant in frames:
		var frame: Dictionary = frame_variant
		for sprite_variant: Variant in frame.get("subsprites", []):
			var sprite: Dictionary = sprite_variant
			var size: Array = sprite.get("size", [8, 8])
			var x := int(sprite.get("x", 0))
			var y := int(sprite.get("y", 0))
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x + int(size[0]))
			max_y = maxi(max_y, y + int(size[1]))
	return {"min_x": min_x, "min_y": min_y, "max_x": max_x, "max_y": max_y}


func _render_frame(frame_variant: Variant, source: Image, canvas_size: Vector2i, pivot: Vector2i) -> Image:
	var output := Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
	output.fill(Color(0, 0, 0, 0))
	var frame: Dictionary = frame_variant
	var subsprites: Array = frame.get("subsprites", [])
	var tiles_wide := source.get_width() / 8
	for sprite_index in range(subsprites.size() - 1, -1, -1):
		var sprite: Dictionary = subsprites[sprite_index]
		var size_data: Array = sprite.get("size", [8, 8])
		var sprite_size := Vector2i(int(size_data[0]), int(size_data[1]))
		var object_tiles_wide := sprite_size.x / 8
		for output_y in sprite_size.y:
			var source_y := sprite_size.y - 1 - output_y if bool(sprite.get("yflip", false)) else output_y
			for output_x in sprite_size.x:
				var source_x := sprite_size.x - 1 - output_x if bool(sprite.get("xflip", false)) else output_x
				var tile_x := source_x / 8
				var tile_y := source_y / 8
				var tile := int(sprite.get("tileNum", 0)) + tile_y * object_tiles_wide + tile_x
				var source_position := Vector2i((tile % tiles_wide) * 8 + source_x % 8, (tile / tiles_wide) * 8 + source_y % 8)
				if source_position.y >= source.get_height():
					continue
				var color := source.get_pixelv(source_position)
				if color.a <= 0.0:
					continue
				var destination := pivot + Vector2i(int(sprite.get("x", 0)) + output_x, int(sprite.get("y", 0)) + output_y)
				if destination.x >= 0 and destination.x < canvas_size.x and destination.y >= 0 and destination.y < canvas_size.y:
					output.set_pixelv(destination, color)
	return output


func _expand_sequence(commands_variant: Variant) -> Dictionary:
	var commands: Array = commands_variant
	var track := PackedInt32Array()
	var command_start_ticks: Array[int] = []
	var loop_start_tick := -1
	for command_index in commands.size():
		command_start_ticks.append(track.size())
		var command: Dictionary = commands[command_index]
		var duration := int(command.get("duration", 255))
		if duration >= 1 and duration <= 253:
			for _tick in duration:
				track.append(int(command.get("frameIdx", 0)))
		elif duration == 254:
			var target_command := int(command.get("frameIdx", 0))
			if target_command >= 0 and target_command < command_start_ticks.size():
				loop_start_tick = command_start_ticks[target_command]
			break
		elif duration == 255:
			break
	return {"track": track, "loop_start_tick": loop_start_tick}


func _round_to_tile(value: int) -> int:
	return maxi(8, ceili(float(value) / 8.0) * 8)


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot read %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return parsed
	push_error("Invalid JSON %s" % path)
	return {}


func _write_json(path: String, value: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value, "\t") + "\n")
	file.close()
