extends SceneTree

const RMZ_SPRITE_MOTION := preload("res://scripts/rmz_sprite_motion.gd")

const LIBRARY_ROOT := "res://assets_local/zero_mmz3/library"
const MANIFEST_PATH := LIBRARY_ROOT + "/source_manifest.json"
const RESOURCE_ROOT := LIBRARY_ROOT + "/resources"
const CATALOG_PATH := LIBRARY_ROOT + "/catalog.json"
const SOURCE_FACING_LEFT := -1


func _init() -> void:
	_build.call_deferred()


func _build() -> void:
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest := _read_json(manifest_absolute)
	if manifest.is_empty() or int(manifest.get("schemaVersion", 0)) != 1:
		_fail("Missing or incompatible ROM extraction manifest: %s" % manifest_absolute)
		return
	var motions: Array = manifest.get("motions", [])
	if motions.size() != 63:
		_fail("Expected 63 Zero motions, found %d" % motions.size())
		return
	var source_sha256 := FileAccess.get_sha256(manifest_absolute)
	var output_absolute := ProjectSettings.globalize_path(RESOURCE_ROOT)
	var staging_absolute := "%s.staging-%d-%d" % [output_absolute, OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(staging_absolute) != OK:
		_fail("Cannot create Resource staging directory: %s" % staging_absolute)
		return

	var catalog_motions: Array = []
	var resource_count := 0
	for motion_data: Variant in motions:
		if not motion_data is Dictionary:
			_remove_tree(staging_absolute)
			_fail("Manifest contains a non-dictionary motion")
			return
		var result := _build_motion(motion_data, source_sha256, staging_absolute)
		if result.is_empty():
			_remove_tree(staging_absolute)
			quit(1)
			return
		catalog_motions.append(result)
		resource_count += int(result.get("submotion_count", 0))

	if resource_count != 137:
		_remove_tree(staging_absolute)
		_fail("Expected 137 submotion Resources, generated %d" % resource_count)
		return
	if not _publish_directory(staging_absolute, output_absolute):
		quit(1)
		return

	var canvas: Dictionary = manifest.get("canvas", {})
	var catalog := {
		"schema": "rmz3-zero-godot-library/v1",
		"generator": "res://tools/build_rmz3_zero_library.gd",
		"source_manifest": MANIFEST_PATH,
		"source_manifest_sha256": source_sha256,
		"rom_sha256": String((manifest.get("rom", {}) as Dictionary).get("sha256", "")),
		"motion_count": catalog_motions.size(),
		"resource_count": resource_count,
		"frame_count": 699,
		"canvas": canvas,
		"source_facing": SOURCE_FACING_LEFT,
		"motions": catalog_motions,
	}
	var catalog_file := FileAccess.open(ProjectSettings.globalize_path(CATALOG_PATH), FileAccess.WRITE)
	if catalog_file == null:
		_fail("Cannot write catalog: %s" % CATALOG_PATH)
		return
	catalog_file.store_string(JSON.stringify(catalog, "\t") + "\n")
	catalog_file.close()
	print("Generated %d reusable Zero motion Resources from %d motions" % [resource_count, catalog_motions.size()])
	quit(0)


func _build_motion(motion_data: Dictionary, manifest_sha256: String, staging_root: String) -> Dictionary:
	var motion_id := int(motion_data.get("id", -1))
	var source_directory := String(motion_data.get("relativeDirectory", ""))
	var symbols: Dictionary = motion_data.get("symbols", {})
	var metadata: Dictionary = motion_data.get("metadata", {})
	var sequence_relative := String(metadata.get("sequence", ""))
	var sequence_path := ProjectSettings.globalize_path(LIBRARY_ROOT.path_join(sequence_relative))
	var sequence_data := _read_json(sequence_path)
	var tracks: Array = sequence_data.get("data", [])
	var frames_data: Array = motion_data.get("frames", [])
	if motion_id < 0 or source_directory.is_empty() or tracks.is_empty() or frames_data.is_empty():
		push_error("Incomplete motion %d (%s)" % [motion_id, source_directory])
		return {}

	var textures: Array[Texture2D] = []
	for frame_data: Variant in frames_data:
		if not frame_data is Dictionary:
			push_error("Invalid frame record in motion %d" % motion_id)
			return {}
		var texture_path := LIBRARY_ROOT.path_join(String(frame_data.get("file", "")))
		if not ResourceLoader.exists(texture_path):
			push_error("Frame has not been imported: %s" % texture_path)
			return {}
		var texture := ResourceLoader.load(texture_path, "Texture2D") as Texture2D
		if texture == null:
			push_error("Cannot load frame: %s" % texture_path)
			return {}
		textures.append(texture)

	var directory_name := "%03d_%s" % [motion_id, _slug(source_directory)]
	var motion_output := staging_root.path_join(directory_name)
	if DirAccess.make_dir_recursive_absolute(motion_output) != OK:
		push_error("Cannot create motion output: %s" % motion_output)
		return {}
	var submotions: Array = []
	for submotion_index in tracks.size():
		if not tracks[submotion_index] is Array:
			push_error("Invalid track %d for motion %d" % [submotion_index, motion_id])
			return {}
		var expanded := _expand_track(tracks[submotion_index], textures.size(), motion_id, submotion_index)
		if expanded.is_empty():
			return {}
		var resource_id := "zero_%03d_sub_%02d" % [motion_id, submotion_index]
		var motion := RMZ_SPRITE_MOTION.new()
		motion.resource_id = StringName(resource_id)
		motion.motion_id = motion_id
		motion.source_motion = String(symbols.get("sequence", source_directory))
		motion.source_submotion = submotion_index
		motion.source_set = source_directory
		motion.source_manifest_sha256 = manifest_sha256
		motion.frames = textures
		motion.tick_track = expanded["tick_track"]
		motion.loop_start_tick = int(expanded["loop_start_tick"])
		motion.pivot = Vector2i(50, 72)
		motion.source_facing = SOURCE_FACING_LEFT
		var errors := motion.validation_errors()
		if not errors.is_empty():
			push_error("Invalid motion %s: %s" % [resource_id, "; ".join(errors)])
			return {}
		var filename := "submotion_%02d.tres" % submotion_index
		var absolute_path := motion_output.path_join(filename)
		if ResourceSaver.save(motion, absolute_path) != OK:
			push_error("Cannot save Resource: %s" % absolute_path)
			return {}
		var resource_path := "%s/%s/%s" % [RESOURCE_ROOT, directory_name, filename]
		submotions.append({
			"submotion": submotion_index,
			"resource_id": resource_id,
			"resource": resource_path,
			"duration_ticks": motion.duration(),
			"loop_start_tick": motion.loop_start_tick,
			"command_count": (tracks[submotion_index] as Array).size(),
		})
	return {
		"motion_id": motion_id,
		"source_directory": source_directory,
		"metasprite_symbol": String(symbols.get("metasprite", "")),
		"sequence_symbol": String(symbols.get("sequence", "")),
		"frame_count": textures.size(),
		"submotion_count": submotions.size(),
		"submotions": submotions,
	}


func _expand_track(commands: Array, frame_count: int, motion_id: int, submotion: int) -> Dictionary:
	var tick_track := PackedInt32Array()
	var command_tick_starts := PackedInt32Array()
	var loop_start_tick := -1
	var found_control := false
	for command_index in commands.size():
		var command: Variant = commands[command_index]
		if not command is Dictionary:
			push_error("Invalid command %d in motion %d submotion %d" % [command_index, motion_id, submotion])
			return {}
		command_tick_starts.append(tick_track.size())
		var frame_index := int(command.get("frameIdx", -1))
		var duration := int(command.get("duration", 0))
		if duration == 255:
			found_control = true
			break
		if duration == 254:
			if frame_index < 0 or frame_index >= command_index:
				push_error("Invalid loop target in motion %d submotion %d" % [motion_id, submotion])
				return {}
			loop_start_tick = int(command_tick_starts[frame_index])
			found_control = true
			break
		if duration <= 0 or duration >= 254 or frame_index < 0 or frame_index >= frame_count:
			push_error("Invalid display command in motion %d submotion %d" % [motion_id, submotion])
			return {}
		for _tick in duration:
			tick_track.append(frame_index)
	if tick_track.is_empty() or not found_control:
		push_error("Incomplete track in motion %d submotion %d" % [motion_id, submotion])
		return {}
	return {"tick_track": tick_track, "loop_start_tick": loop_start_tick}


func _slug(value: String) -> String:
	return value.to_lower().replace("/", "__").replace(" ", "_").replace("-", "_")


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


func _publish_directory(staging: String, destination: String) -> bool:
	var backup := "%s.backup-%d-%d" % [destination, OS.get_process_id(), Time.get_ticks_usec()]
	var had_destination := DirAccess.dir_exists_absolute(destination)
	if had_destination and DirAccess.rename_absolute(destination, backup) != OK:
		push_error("Cannot move previous Resource directory: %s" % destination)
		_remove_tree(staging)
		return false
	if DirAccess.rename_absolute(staging, destination) != OK:
		if had_destination:
			DirAccess.rename_absolute(backup, destination)
		push_error("Cannot publish Resource directory: %s" % destination)
		_remove_tree(staging)
		return false
	if had_destination:
		_remove_tree(backup)
	return true


func _remove_tree(root: String) -> bool:
	if not DirAccess.dir_exists_absolute(root):
		return true
	var directory := DirAccess.open(root)
	if directory == null:
		return false
	for filename in directory.get_files():
		if directory.remove(filename) != OK:
			return false
	for child in directory.get_directories():
		if not _remove_tree(root.path_join(child)):
			return false
	directory = null
	return DirAccess.remove_absolute(root) == OK


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
