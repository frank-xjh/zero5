extends SceneTree

const RMZ_SPRITE_MOTION := preload("res://scripts/rmz_sprite_motion.gd")

const MANIFEST_PATH := "res://assets_local/zero_mmz3/oam_reference/manifest.json"
const FRAME_ROOT := "res://assets_local/zero_mmz3/frames"
const OUTPUT_ROOT := "res://assets_local/zero_mmz3/resources/combat_effects"
const SOURCE_FACING_LEFT := -1

const MOTION_SPECS := [
	{"id": "buster_normal", "motion_id": 133, "source_motion": "DM133_LEMON", "set": "buster_lemon", "submotion": 0},
	{"id": "buster_semi_spawn", "motion_id": 134, "source_motion": "DM134_UNK", "set": "buster_semi_spawn", "submotion": 0},
	{"id": "buster_semi_flight", "motion_id": 135, "source_motion": "DM135_UNK", "set": "buster_semi_flight", "submotion": 0},
	{"id": "buster_full_spawn", "motion_id": 136, "source_motion": "DM136_UNK", "set": "buster_full_spawn", "submotion": 0},
	{"id": "buster_full_flight", "motion_id": 137, "source_motion": "DM137_UNK", "set": "buster_full_flight", "submotion": 0},
	{"id": "charge_main_semi", "motion_id": 0, "source_motion": "SM000_BATTLE_EFFECT", "set": "charge_effect_semi", "submotion": 8},
	{"id": "charge_main_full", "motion_id": 0, "source_motion": "SM000_BATTLE_EFFECT", "set": "charge_effect_full", "submotion": 8},
	{"id": "charge_sub_semi", "motion_id": 0, "source_motion": "SM000_BATTLE_EFFECT", "set": "charge_effect_semi", "submotion": 18},
	{"id": "charge_sub_full", "motion_id": 0, "source_motion": "SM000_BATTLE_EFFECT", "set": "charge_effect_full", "submotion": 18},
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var manifest_absolute := ProjectSettings.globalize_path(MANIFEST_PATH)
	var manifest := _read_json(manifest_absolute)
	if manifest.is_empty() or String(manifest.get("schema", "")) != "rmz3-zero-oam-reference/v1":
		push_error("Missing or incompatible RMZ3 render manifest: %s" % manifest_absolute)
		quit(1)
		return
	var manifest_sha256 := FileAccess.get_sha256(manifest_absolute)
	var sets_by_name: Dictionary = {}
	for set_data: Variant in manifest.get("sets", []):
		if set_data is Dictionary:
			sets_by_name[String(set_data.get("name", ""))] = set_data

	var output_absolute := ProjectSettings.globalize_path(OUTPUT_ROOT)
	var output_parent := output_absolute.get_base_dir()
	var staging_absolute := output_parent.path_join(
		".%s.staging-%d-%d" % [output_absolute.get_file(), OS.get_process_id(), Time.get_ticks_usec()]
	)
	if DirAccess.make_dir_recursive_absolute(staging_absolute) != OK:
		push_error("Cannot create combat Resource staging directory: %s" % staging_absolute)
		quit(1)
		return

	var catalog_entries: Array = []
	for spec: Dictionary in MOTION_SPECS:
		var build_result := _build_motion(spec, sets_by_name, manifest_sha256)
		if build_result.is_empty():
			_remove_tree(staging_absolute)
			quit(1)
			return
		var motion: RmzSpriteMotion = build_result["motion"]
		var resource_path := staging_absolute.path_join("%s.tres" % String(spec["id"]))
		if ResourceSaver.save(motion, resource_path) != OK:
			push_error("Cannot save generated combat Resource: %s" % resource_path)
			_remove_tree(staging_absolute)
			quit(1)
			return
		var reloaded := ResourceLoader.load(resource_path, "RmzSpriteMotion", ResourceLoader.CACHE_MODE_IGNORE) as RmzSpriteMotion
		if reloaded == null or not reloaded.validate():
			push_error("Generated combat Resource failed reload validation: %s" % resource_path)
			_remove_tree(staging_absolute)
			quit(1)
			return
		catalog_entries.append(build_result["catalog"])

	var catalog := {
		"schema": "rmz3-combat-effect-library/v1",
		"generator": "tools/build_rmz3_combat_resources.gd",
		"source_manifest": MANIFEST_PATH,
		"source_manifest_sha256": manifest_sha256,
		"resource_count": MOTION_SPECS.size(),
		"resources": catalog_entries,
	}
	var catalog_path := staging_absolute.path_join("catalog.json")
	var catalog_file := FileAccess.open(catalog_path, FileAccess.WRITE)
	if catalog_file == null:
		push_error("Cannot write generated combat Resource catalog: %s" % catalog_path)
		_remove_tree(staging_absolute)
		quit(1)
		return
	catalog_file.store_string(JSON.stringify(catalog, "\t") + "\n")
	catalog_file.close()

	if not _publish_directory(staging_absolute, output_absolute):
		quit(1)
		return
	print("Generated %d reusable RMZ3 combat Resources at %s" % [MOTION_SPECS.size(), output_absolute])
	quit(0)


func _build_motion(spec: Dictionary, sets_by_name: Dictionary, manifest_sha256: String) -> Dictionary:
	var set_name := String(spec["set"])
	if not sets_by_name.has(set_name):
		push_error("Combat Resource source set is absent from the manifest: %s" % set_name)
		return {}
	var set_data: Dictionary = sets_by_name[set_name]
	var runtime_mirror: Variant = set_data.get("runtime_mirror")
	if not runtime_mirror is Dictionary:
		push_error("Combat Resource source set has no runtime mirror: %s" % set_name)
		return {}
	var runtime_name := String(runtime_mirror.get("name", ""))
	var frame_count := int(runtime_mirror.get("frame_count", 0))
	var sequence_tracks: Array = set_data.get("sequence_tracks", [])
	var submotion := int(spec["submotion"])
	if submotion < 0 or submotion >= sequence_tracks.size() or not sequence_tracks[submotion] is Array:
		push_error("Invalid submotion %d for combat Resource set %s" % [submotion, set_name])
		return {}

	var expanded := _expand_track(sequence_tracks[submotion] as Array, frame_count, set_name, submotion)
	if expanded.is_empty():
		return {}
	var textures: Array[Texture2D] = []
	for frame_index in frame_count:
		var texture_path := "%s/%s_%02d.png" % [FRAME_ROOT, runtime_name, frame_index]
		if not ResourceLoader.exists(texture_path):
			push_error("Generated combat frame has not been imported: %s" % texture_path)
			return {}
		var texture := ResourceLoader.load(texture_path, "Texture2D") as Texture2D
		if texture == null:
			push_error("Cannot load generated combat frame: %s" % texture_path)
			return {}
		textures.append(texture)

	var render_data: Dictionary = set_data.get("render", {})
	var pivot_data: Dictionary = render_data.get("pivot", {})
	var motion := RMZ_SPRITE_MOTION.new()
	motion.resource_id = StringName(spec["id"])
	motion.motion_id = int(spec["motion_id"])
	motion.source_motion = String(spec["source_motion"])
	motion.source_submotion = submotion
	motion.source_set = set_name
	motion.source_manifest_sha256 = manifest_sha256
	motion.frames = textures
	motion.tick_track = expanded["tick_track"]
	motion.pivot = Vector2i(int(pivot_data.get("x", 50)), int(pivot_data.get("y", 72)))
	motion.source_facing = SOURCE_FACING_LEFT
	motion.loop_start_tick = int(expanded["loop_start_tick"])
	var errors := motion.validation_errors()
	if not errors.is_empty():
		push_error("Invalid generated combat Resource %s: %s" % [String(spec["id"]), "; ".join(errors)])
		return {}
	return {
		"motion": motion,
		"catalog": {
			"id": String(spec["id"]),
			"file": "%s.tres" % String(spec["id"]),
			"motion_id": motion.motion_id,
			"source_motion": motion.source_motion,
			"source_submotion": motion.source_submotion,
			"source_set": motion.source_set,
			"frame_count": motion.frames.size(),
			"expanded_track_ticks": motion.tick_track.size(),
			"total_intro_ticks": motion.duration(),
			"loop_start_tick": motion.loop_start_tick,
			"pivot": {"x": motion.pivot.x, "y": motion.pivot.y},
			"source_facing": motion.source_facing,
		},
	}


func _expand_track(commands: Array, frame_count: int, set_name: String, submotion: int) -> Dictionary:
	var tick_track := PackedInt32Array()
	var command_tick_starts := PackedInt32Array()
	var loop_start_tick := -1
	var found_control := false
	for command_index in commands.size():
		var command: Variant = commands[command_index]
		if not command is Dictionary:
			push_error("Invalid command %d in %s submotion %d" % [command_index, set_name, submotion])
			return {}
		command_tick_starts.append(tick_track.size())
		var frame_index := int(command.get("frameIdx", -1))
		var duration := int(command.get("duration", 0))
		if duration == 255:
			found_control = true
			break
		if duration == 254:
			if frame_index < 0 or frame_index >= command_index:
				push_error("Invalid AC_GOTO target in %s submotion %d" % [set_name, submotion])
				return {}
			loop_start_tick = int(command_tick_starts[frame_index])
			found_control = true
			break
		if duration <= 0 or duration >= 254 or frame_index < 0 or frame_index >= frame_count:
			push_error("Invalid display command in %s submotion %d" % [set_name, submotion])
			return {}
		for _tick in duration:
			tick_track.append(frame_index)
	if tick_track.is_empty() or not found_control:
		push_error("Combat Resource track is incomplete: %s submotion %d" % [set_name, submotion])
		return {}
	return {"tick_track": tick_track, "loop_start_tick": loop_start_tick}


func _read_json(path: String) -> Dictionary:
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null:
		return {}
	var parsed: Variant = JSON.parse_string(input.get_as_text())
	input.close()
	return parsed if parsed is Dictionary else {}


func _publish_directory(staging: String, destination: String) -> bool:
	var backup := "%s.backup-%d-%d" % [destination, OS.get_process_id(), Time.get_ticks_usec()]
	var had_destination := DirAccess.dir_exists_absolute(destination)
	if had_destination and DirAccess.rename_absolute(destination, backup) != OK:
		push_error("Cannot stage the previous combat Resource directory: %s" % destination)
		_remove_tree(staging)
		return false
	if DirAccess.rename_absolute(staging, destination) != OK:
		if had_destination:
			DirAccess.rename_absolute(backup, destination)
		push_error("Cannot publish combat Resource directory: %s" % destination)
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
