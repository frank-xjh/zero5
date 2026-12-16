extends SceneTree

const ASSET_ROOT := "res://assets_local/zero_mmz3"
const REFERENCE_FRAMES_ROOT := "res://assets_local/zero_mmz3/oam_reference/frames"
const RUNTIME_FRAMES_ROOT := "res://assets_local/zero_mmz3/frames"
const MANIFEST_PATH := "res://assets_local/zero_mmz3/oam_reference/manifest.json"
const CANVAS_SIZE := Vector2i(96, 96)
const ACTOR_PIVOT := Vector2i(50, 72)
const EFFECT_CANVAS_SIZE := Vector2i(160, 128)
const EFFECT_PIVOT := Vector2i(80, 96)
const PROJECTILE_CANVAS_SIZE := Vector2i(96, 64)
const PROJECTILE_PIVOT := Vector2i(48, 32)
const LEGACY_RUNTIME_ANCHOR := Vector2i(48, 60)
const ALIGNMENT_OFFSET := ACTOR_PIVOT - LEGACY_RUNTIME_ANCHOR
const TRANSPARENT_KEY := Color8(74, 148, 148)
const DECOMP_COMMIT := "2a28700e0a74edd9578737c3b3435ced9d074045"
const EXPECTED_ROM_SIZE_BYTES := 8_388_608
const EXPECTED_ROM_SHA256 := "d4385d42557b111426f44c78d2272cd578d59d472d7e1a108ba6fee6bab3162b"
const EXPECTED_SET_COUNT := 35
const EXPECTED_REFERENCE_FRAME_COUNT := 514
const EXPECTED_RUNTIME_FRAME_COUNT := 466

const CHARGE_SEMI_PALETTE := [
	[0, 0, 0], [0, 0, 255], [32, 32, 32], [172, 148, 156],
	[222, 213, 213], [213, 32, 0], [255, 41, 65], [24, 230, 131],
	[98, 255, 222], [148, 74, 82], [189, 98, 49], [255, 115, 8],
	[255, 156, 8], [255, 205, 32], [246, 255, 131], [255, 255, 255],
]
const CHARGE_FULL_PALETTE := [
	[0, 0, 0], [0, 0, 255], [32, 32, 32], [98, 172, 213],
	[156, 222, 255], [57, 148, 123], [49, 180, 106], [255, 156, 57],
	[255, 255, 164], [65, 106, 156], [57, 156, 197], [49, 189, 205],
	[32, 246, 230], [180, 255, 222], [222, 255, 197], [255, 255, 255],
]

# Base movement sets remain reference-only unless they have a distinct runtime
# alias. This avoids replacing the hand-selected TSR animation tracks.
const FRAME_SETS := [
	{"name": "idle", "category": "movement", "relative": "idle"},
	{"name": "run", "category": "movement", "relative": "run"},
	{"name": "dash", "category": "movement", "relative": "dash"},
	{"name": "air", "category": "movement", "relative": "air"},
	{"name": "wall", "category": "movement", "relative": "wall", "runtime_name": "wall_base"},
	{"name": "wall_jump", "category": "movement", "relative": "wall_jump", "runtime_name": "wall_jump_dash"},
	{"name": "buster_idle", "category": "buster", "relative": "buster/buster", "runtime_name": "buster_idle"},
	{"name": "buster_run", "category": "buster", "relative": "buster/run", "runtime_name": "buster_run"},
	{"name": "buster_dash", "category": "buster", "relative": "buster/dash", "runtime_name": "buster_dash"},
	{"name": "buster_air", "category": "buster", "relative": "buster/air", "runtime_name": "buster_air"},
	{"name": "buster_wall", "category": "buster", "relative": "buster/wall", "runtime_name": "buster_wall"},
	{"name": "saber_run_1", "category": "saber", "relative": "saber/run/1", "runtime_name": "saber_run_1"},
	{"name": "saber_run_2", "category": "saber", "relative": "saber/run/2", "runtime_name": "saber_run_2"},
	{"name": "saber_1_effect", "category": "saber_effect", "relative": "../weapon/triple_slash_1", "runtime_name": "saber_1_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_2_effect", "category": "saber_effect", "relative": "../weapon/triple_slash_2", "runtime_name": "saber_2_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_3_effect", "category": "saber_effect", "relative": "../weapon/triple_slash_3", "runtime_name": "saber_3_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_walk_effect", "category": "saber_effect", "relative": "../weapon/saber_walk", "runtime_name": "saber_walk_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_dash_effect", "category": "saber_effect", "relative": "../weapon/saber_dash", "runtime_name": "saber_dash_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_charge_effect", "category": "saber_effect", "relative": "../weapon/charge_saber_94", "runtime_name": "saber_charge_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_air_effect", "category": "saber_effect", "relative": "../weapon/saber_98", "runtime_name": "saber_air_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "saber_wall_effect", "category": "saber_effect", "relative": "../weapon/charge_saber_air_101", "runtime_name": "saber_wall_effect", "transparent_key_rgb": [0, 0, 0]},
	{"name": "buster_lemon", "category": "buster_projectile", "relative": "../weapon/lemon", "runtime_name": "buster_lemon", "transparent_key_rgb": [0, 0, 0]},
	{"name": "buster_semi_spawn", "category": "buster_projectile", "relative": "../weapon/unk_86", "runtime_name": "buster_semi_spawn", "transparent_key_rgb": [0, 0, 0]},
	{"name": "buster_semi_flight", "category": "buster_projectile", "relative": "../weapon/unk_87", "runtime_name": "buster_semi_flight", "transparent_key_rgb": [0, 0, 0]},
	{"name": "buster_full_spawn", "category": "buster_projectile", "relative": "../weapon/unk_88", "runtime_name": "buster_full_spawn", "transparent_key_rgb": [0, 0, 0]},
	{"name": "buster_full_flight", "category": "buster_projectile", "relative": "../weapon/unk_89", "runtime_name": "buster_full_flight", "transparent_key_rgb": [0, 0, 0]},
	{"name": "charge_effect_semi", "category": "charge_effect", "relative": "../../static/effects", "runtime_name": "charge_effect_semi", "single_sheet": "sheet.png"},
	{"name": "charge_effect_full", "category": "charge_effect", "relative": "../../static/effects", "runtime_name": "charge_effect_full", "single_sheet": "sheet.png", "palette_variant": "charge_full"},
	{"name": "saber_1", "category": "saber", "relative": "saber/triple_slash/1", "runtime_name": "saber_1"},
	{"name": "saber_2", "category": "saber", "relative": "saber/triple_slash/2", "runtime_name": "saber_2"},
	{"name": "saber_3", "category": "saber", "relative": "saber/triple_slash/3", "runtime_name": "saber_3"},
	{"name": "saber_dash", "category": "saber", "relative": "saber/dash", "runtime_name": "saber_dash"},
	{"name": "saber_air", "category": "saber", "relative": "saber/air", "runtime_name": "saber_air"},
	{"name": "saber_charge", "category": "saber", "relative": "saber/charge", "runtime_name": "saber_charge"},
	{"name": "saber_wall", "category": "saber", "relative": "saber/wall", "runtime_name": "saber_wall"},
]


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var source_input := ProjectSettings.globalize_path(
		"res://../assets_local/capcom_reference/zero_mmz3/rmz3_dynamic"
	)
	var rom_path := ""
	if not arguments.is_empty():
		source_input = arguments[0]
	if arguments.size() >= 2:
		rom_path = arguments[1]

	var zero_root := _resolve_zero_root(source_input)
	if zero_root.is_empty():
		push_error("Cannot find RMZ3 dynamic Zero source below: %s" % source_input)
		quit(1)
		return
	var rom_metadata := _read_rom_metadata(rom_path)
	if rom_metadata.is_empty() and not rom_path.is_empty():
		quit(1)
		return

	var asset_root := ProjectSettings.globalize_path(ASSET_ROOT)
	var final_reference_frames := ProjectSettings.globalize_path(REFERENCE_FRAMES_ROOT)
	var final_runtime_frames := ProjectSettings.globalize_path(RUNTIME_FRAMES_ROOT)
	var final_manifest := ProjectSettings.globalize_path(MANIFEST_PATH)
	var staging_root := _unique_sibling_path(asset_root, "staging")
	if not _prepare_staging_asset_root(asset_root, staging_root):
		_discard_staging(staging_root)
		quit(1)
		return
	var reference_root := staging_root.path_join("oam_reference")
	var reference_frames := reference_root.path_join("frames")
	var runtime_frames := staging_root.path_join("frames")
	for directory in [reference_root, reference_frames, runtime_frames]:
		var directory_error := DirAccess.make_dir_recursive_absolute(directory)
		if directory_error != OK:
			push_error("Cannot create output directory: %s" % directory)
			_discard_staging(staging_root)
			quit(1)
			return
	if not _clear_managed_runtime_outputs(runtime_frames):
		_discard_staging(staging_root)
		quit(1)
		return

	var manifest := _new_manifest(source_input, zero_root, rom_metadata)
	var manifest_sets: Array = manifest["sets"]
	var reference_hash_lines := PackedStringArray()
	var runtime_hash_lines := PackedStringArray()
	var reference_frame_count := 0
	var runtime_frame_count := 0

	for frame_set: Dictionary in FRAME_SETS:
		var set_result := _render_set(frame_set, zero_root, reference_frames, runtime_frames)
		if set_result.is_empty():
			_discard_staging(staging_root)
			quit(1)
			return
		manifest_sets.append(set_result["manifest"])
		reference_frame_count += int(set_result["reference_frame_count"])
		runtime_frame_count += int(set_result["runtime_frame_count"])
		for hash_line: String in set_result["reference_hash_lines"]:
			reference_hash_lines.append(hash_line)
		for hash_line: String in set_result["runtime_hash_lines"]:
			runtime_hash_lines.append(hash_line)

	if FRAME_SETS.size() != EXPECTED_SET_COUNT \
			or reference_frame_count != EXPECTED_REFERENCE_FRAME_COUNT \
			or runtime_frame_count != EXPECTED_RUNTIME_FRAME_COUNT:
		push_error(
			"Unexpected extraction totals: %d sets, %d reference frames, %d runtime frames"
			% [FRAME_SETS.size(), reference_frame_count, runtime_frame_count]
		)
		_discard_staging(staging_root)
		quit(1)
		return

	manifest["totals"] = {
		"sets": FRAME_SETS.size(),
		"reference_frames": reference_frame_count,
		"runtime_mirror_frames": runtime_frame_count,
	}
	manifest["output"] = {
		"reference_frames_path": final_reference_frames,
		"runtime_mirror_path": final_runtime_frames,
		"reference_frames_sha256": _hash_lines(reference_hash_lines),
		"runtime_mirror_sha256": _hash_lines(runtime_hash_lines),
	}

	var staged_manifest := reference_root.path_join("manifest.json")
	var manifest_file := FileAccess.open(staged_manifest, FileAccess.WRITE)
	if manifest_file == null:
		push_error("Cannot write staged manifest: %s" % staged_manifest)
		_discard_staging(staging_root)
		quit(1)
		return
	manifest_file.store_string(JSON.stringify(manifest, "\t") + "\n")
	manifest_file.close()
	if not _validate_staged_output(reference_frames, runtime_frames, staged_manifest, manifest):
		_discard_staging(staging_root)
		quit(1)
		return
	var publish_result := _publish_staged_asset_root(staging_root, asset_root)
	if not bool(publish_result["ok"]):
		if not bool(publish_result["preserve_staging"]):
			_discard_staging(staging_root)
		quit(1)
		return

	print(
		"Rendered %d exact RMZ3 Zero metasprites across %d sets to %s"
		% [reference_frame_count, FRAME_SETS.size(), final_reference_frames]
	)
	print("Mirrored %d runtime frames to %s" % [runtime_frame_count, final_runtime_frames])
	print("Manifest: %s" % final_manifest)
	print("Manifest SHA-256: %s" % FileAccess.get_sha256(final_manifest))
	quit(0)


func _new_manifest(source_input: String, zero_root: String, rom_metadata: Dictionary) -> Dictionary:
	return {
		"schema": "rmz3-zero-oam-reference/v1",
		"generator": "tools/render_rmz3_zero_reference.gd",
		"source": {
			"requested_path": ProjectSettings.globalize_path(source_input),
			"dynamic_zero_root": zero_root,
			"decomp_commit": DECOMP_COMMIT,
			"rom": rom_metadata if not rom_metadata.is_empty() else null,
		},
		"render": {
			"canvas": {"width": CANVAS_SIZE.x, "height": CANVAS_SIZE.y},
			"actor_pivot": {"x": ACTOR_PIVOT.x, "y": ACTOR_PIVOT.y},
			"source_oam_origin": {"x": 0, "y": 0},
			"source_oam_origin_in_canvas": {"x": ACTOR_PIVOT.x, "y": ACTOR_PIVOT.y},
			"legacy_runtime_anchor": {
				"x": LEGACY_RUNTIME_ANCHOR.x,
				"y": LEGACY_RUNTIME_ANCHOR.y,
			},
			"alignment_offset": {"x": ALIGNMENT_OFFSET.x, "y": ALIGNMENT_OFFSET.y},
			"pixel_format": "RGBA8",
			"default_transparent_key_rgb": [74, 148, 148],
			"subsprite_composite_order": "reverse_oam_index",
		},
		"sets": [],
	}


func _resolve_zero_root(source_input: String) -> String:
	var source_absolute := ProjectSettings.globalize_path(source_input).simplify_path()
	var candidates := [
		source_absolute.path_join("sprites/dynamic/zero"),
		source_absolute.path_join("zero"),
		source_absolute,
	]
	for candidate: String in candidates:
		if FileAccess.file_exists(candidate.path_join("idle/metasprite.json")):
			return candidate
	return ""


func _read_rom_metadata(rom_path: String) -> Dictionary:
	if rom_path.is_empty():
		return {}
	var absolute := ProjectSettings.globalize_path(rom_path).simplify_path()
	var rom_file := FileAccess.open(absolute, FileAccess.READ)
	if rom_file == null:
		push_error("Cannot read ROM for source verification: %s" % absolute)
		return {}
	var size_bytes := rom_file.get_length()
	rom_file.close()
	var sha256 := FileAccess.get_sha256(absolute)
	if size_bytes != EXPECTED_ROM_SIZE_BYTES or sha256 != EXPECTED_ROM_SHA256:
		push_error(
			"ROM does not match the expected Japanese Rev.00 dump: %s"
			% absolute
		)
		return {}
	return {
		"path": absolute,
		"filename": absolute.get_file(),
		"size_bytes": size_bytes,
		"sha256": sha256,
		"verified_expected_jp_rev00": true,
	}


func _unique_sibling_path(target_root: String, purpose: String) -> String:
	var parent := target_root.get_base_dir()
	var nonce := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	return parent.path_join(".%s.%s-%s" % [target_root.get_file(), purpose, nonce])


func _prepare_staging_asset_root(asset_root: String, staging_root: String) -> bool:
	if DirAccess.dir_exists_absolute(staging_root) or FileAccess.file_exists(staging_root):
		push_error("Refusing to reuse an existing staging path: %s" % staging_root)
		return false
	var make_error := DirAccess.make_dir_recursive_absolute(staging_root)
	if make_error != OK:
		push_error("Cannot create staging asset root: %s" % staging_root)
		return false
	if not DirAccess.dir_exists_absolute(asset_root):
		return true
	return _copy_directory_contents(asset_root, staging_root, true)


func _copy_directory_contents(source: String, destination: String, skip_reference: bool) -> bool:
	var source_directory := DirAccess.open(source)
	if source_directory == null:
		push_error("Cannot open asset directory for staging: %s" % source)
		return false
	for filename in source_directory.get_files():
		var copy_error := DirAccess.copy_absolute(
			source.path_join(filename),
			destination.path_join(filename)
		)
		if copy_error != OK:
			push_error("Cannot stage asset file: %s" % source.path_join(filename))
			return false
	for directory_name in source_directory.get_directories():
		if skip_reference and directory_name == "oam_reference":
			continue
		var source_child := source.path_join(directory_name)
		var destination_child := destination.path_join(directory_name)
		var make_error := DirAccess.make_dir_recursive_absolute(destination_child)
		if make_error != OK:
			push_error("Cannot create staged asset directory: %s" % destination_child)
			return false
		if not _copy_directory_contents(source_child, destination_child, false):
			return false
	return true


func _clear_managed_runtime_outputs(directory_path: String) -> bool:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		push_error("Cannot open staged runtime output directory: %s" % directory_path)
		return false
	for filename in directory.get_files():
		if not _is_managed_runtime_output(filename):
			continue
		var remove_error := directory.remove(filename)
		if remove_error != OK:
			push_error("Cannot remove stale managed runtime frame: %s" % directory_path.path_join(filename))
			return false
	return true


func _is_managed_runtime_output(filename: String) -> bool:
	var stem := ""
	if filename.ends_with(".png.import"):
		stem = filename.trim_suffix(".png.import")
	elif filename.ends_with(".png"):
		stem = filename.trim_suffix(".png")
	else:
		return false
	for frame_set: Dictionary in FRAME_SETS:
		var runtime_name := String(frame_set.get("runtime_name", ""))
		var prefix := runtime_name + "_"
		if not runtime_name.is_empty() and stem.begins_with(prefix):
			return stem.substr(prefix.length()).is_valid_int()
	return false


func _discard_staging(staging_root: String) -> void:
	if not _remove_tree(staging_root, false):
		push_warning("Could not remove incomplete staging directory: %s" % staging_root)


func _remove_tree(root: String, report_errors: bool = true) -> bool:
	if not DirAccess.dir_exists_absolute(root):
		return true
	var directory := DirAccess.open(root)
	if directory == null:
		if report_errors:
			push_error("Cannot open directory for removal: %s" % root)
		return false
	for filename in directory.get_files():
		var remove_file_error := directory.remove(filename)
		if remove_file_error != OK:
			if report_errors:
				push_error("Cannot remove file: %s" % root.path_join(filename))
			return false
	for directory_name in directory.get_directories():
		if not _remove_tree(root.path_join(directory_name), report_errors):
			return false
	directory = null
	var remove_directory_error := DirAccess.remove_absolute(root)
	if remove_directory_error != OK:
		if report_errors:
			push_error("Cannot remove directory: %s" % root)
		return false
	return true


func _publish_staged_asset_root(staging_root: String, asset_root: String) -> Dictionary:
	var backup_root := _unique_sibling_path(asset_root, "backup")
	var had_existing_output := DirAccess.dir_exists_absolute(asset_root)
	if had_existing_output:
		var backup_error := DirAccess.rename_absolute(asset_root, backup_root)
		if backup_error != OK:
			push_error("Cannot move existing asset output aside: %s" % asset_root)
			return {"ok": false, "preserve_staging": false}
	var publish_error := DirAccess.rename_absolute(staging_root, asset_root)
	if publish_error != OK:
		if had_existing_output:
			var restore_error := DirAccess.rename_absolute(backup_root, asset_root)
			if restore_error != OK:
				push_error(
					"Cannot publish staged output or restore the original; original: %s; staged: %s"
					% [backup_root, staging_root]
				)
				return {"ok": false, "preserve_staging": true}
		push_error("Cannot publish staged asset output: %s" % staging_root)
		return {"ok": false, "preserve_staging": not had_existing_output}
	if had_existing_output and not _remove_tree(backup_root, false):
		push_warning("Published output, but could not remove backup: %s" % backup_root)
	return {"ok": true, "preserve_staging": false}


func _validate_staged_output(
	reference_frames: String,
	runtime_frames: String,
	manifest_path: String,
	manifest: Dictionary
) -> bool:
	var raw_manifest_file := FileAccess.open(manifest_path, FileAccess.READ)
	if raw_manifest_file == null:
		push_error("Cannot read staged manifest: %s" % manifest_path)
		return false
	var raw_manifest := raw_manifest_file.get_as_text()
	raw_manifest_file.close()
	if raw_manifest != JSON.stringify(manifest, "\t") + "\n":
		push_error("Staged manifest bytes do not match the completed render")
		return false
	var written_manifest := _read_json_dictionary(manifest_path, "sets")
	if written_manifest.is_empty():
		return false
	if String(written_manifest.get("schema", "")) != "rmz3-zero-oam-reference/v1":
		push_error("Staged manifest has the wrong schema: %s" % manifest_path)
		return false
	var written_totals: Dictionary = written_manifest.get("totals", {})
	if int(written_totals.get("sets", -1)) != EXPECTED_SET_COUNT \
			or int(written_totals.get("reference_frames", -1)) != EXPECTED_REFERENCE_FRAME_COUNT \
			or int(written_totals.get("runtime_mirror_frames", -1)) != EXPECTED_RUNTIME_FRAME_COUNT:
		push_error("Staged manifest has unexpected totals: %s" % manifest_path)
		return false

	var expected_reference: Dictionary = {}
	var expected_runtime: Dictionary = {}
	for set_data: Dictionary in manifest["sets"]:
		for frame_data: Dictionary in set_data["frames"]:
			var reference_filename := String(frame_data["file"])
			if expected_reference.has(reference_filename):
				push_error("Duplicate staged reference frame: %s" % reference_filename)
				return false
			expected_reference[reference_filename] = String(frame_data["sha256"])
		var runtime_mirror: Variant = set_data.get("runtime_mirror")
		if runtime_mirror is Dictionary:
			for runtime_data: Dictionary in runtime_mirror["frames"]:
				var runtime_filename := String(runtime_data["file"])
				if expected_runtime.has(runtime_filename):
					push_error("Duplicate staged runtime frame: %s" % runtime_filename)
					return false
				expected_runtime[runtime_filename] = String(runtime_data["sha256"])
	if expected_reference.size() != EXPECTED_REFERENCE_FRAME_COUNT \
			or expected_runtime.size() != EXPECTED_RUNTIME_FRAME_COUNT:
		push_error("Staged manifest frame lists do not match the expected totals")
		return false

	var reference_hash_lines := PackedStringArray()
	for filename: String in expected_reference:
		var frame_path := reference_frames.path_join(filename)
		if not FileAccess.file_exists(frame_path):
			push_error("Missing staged reference frame: %s" % frame_path)
			return false
		var frame_hash := FileAccess.get_sha256(frame_path)
		if frame_hash != String(expected_reference[filename]):
			push_error("Staged reference frame hash mismatch: %s" % frame_path)
			return false
		reference_hash_lines.append("%s  %s" % [frame_hash, filename])
	var reference_directory := DirAccess.open(reference_frames)
	if reference_directory == null:
		push_error("Cannot inspect staged reference frames: %s" % reference_frames)
		return false
	var reference_png_count := 0
	for filename in reference_directory.get_files():
		if filename.ends_with(".png"):
			reference_png_count += 1
			if not expected_reference.has(filename):
				push_error("Undeclared staged reference frame: %s" % filename)
				return false
	if reference_png_count != EXPECTED_REFERENCE_FRAME_COUNT:
		push_error("Staged reference directory has the wrong PNG count")
		return false

	var runtime_hash_lines := PackedStringArray()
	for filename: String in expected_runtime:
		var frame_path := runtime_frames.path_join(filename)
		if not FileAccess.file_exists(frame_path):
			push_error("Missing staged runtime frame: %s" % frame_path)
			return false
		var frame_hash := FileAccess.get_sha256(frame_path)
		if frame_hash != String(expected_runtime[filename]):
			push_error("Staged runtime frame hash mismatch: %s" % frame_path)
			return false
		runtime_hash_lines.append("%s  %s" % [frame_hash, filename])
	var runtime_directory := DirAccess.open(runtime_frames)
	if runtime_directory == null:
		push_error("Cannot inspect staged runtime frames: %s" % runtime_frames)
		return false
	var managed_runtime_png_count := 0
	for filename in runtime_directory.get_files():
		if filename.ends_with(".png") and _is_managed_runtime_output(filename):
			managed_runtime_png_count += 1
			if not expected_runtime.has(filename):
				push_error("Undeclared staged runtime frame: %s" % filename)
				return false
	if managed_runtime_png_count != EXPECTED_RUNTIME_FRAME_COUNT:
		push_error("Staged runtime directory has the wrong managed PNG count")
		return false

	var output_data: Dictionary = manifest["output"]
	if _hash_lines(reference_hash_lines) != String(output_data["reference_frames_sha256"]) \
			or _hash_lines(runtime_hash_lines) != String(output_data["runtime_mirror_sha256"]):
		push_error("Staged aggregate frame hashes do not match the manifest")
		return false
	return true


func _render_set(
	frame_set: Dictionary,
	zero_root: String,
	reference_output: String,
	runtime_output: String
) -> Dictionary:
	var output_name := String(frame_set["name"])
	var source_relative := String(frame_set["relative"])
	var source_directory := zero_root.path_join(source_relative).simplify_path()
	var metadata_path := source_directory.path_join("metasprite.json")
	var sequence_path := source_directory.path_join("sequence.json")
	var metadata := _read_json_dictionary(metadata_path, "data")
	var sequence := _read_json_dictionary(sequence_path, "data")
	if metadata.is_empty() or sequence.is_empty():
		return {}

	var frames: Array = metadata["data"]
	var sequence_tracks: Array = sequence["data"]
	if frames.is_empty():
		push_error("Metasprite set contains no frames: %s" % metadata_path)
		return {}
	if not _validate_sequence(sequence_tracks, frames.size(), sequence_path):
		return {}

	var sheet_cache: Dictionary = {}
	var sheet_manifest: Array = []
	var frame_manifest: Array = []
	var runtime_manifest: Array = []
	var reference_hash_lines := PackedStringArray()
	var runtime_hash_lines := PackedStringArray()
	var source_hash_lines := PackedStringArray([
		"%s  metasprite.json" % FileAccess.get_sha256(metadata_path),
		"%s  sequence.json" % FileAccess.get_sha256(sequence_path),
	])
	var runtime_name := String(frame_set.get("runtime_name", ""))
	var canvas_size := _canvas_size_for(frame_set)
	var sprite_pivot := _pivot_for(frame_set)
	var transparent_key_rgb: Array = frame_set.get("transparent_key_rgb", [74, 148, 148])
	var transparent_key := Color8(
		int(transparent_key_rgb[0]),
		int(transparent_key_rgb[1]),
		int(transparent_key_rgb[2])
	)

	for frame_index in frames.size():
		var frame: Dictionary = frames[frame_index]
		if not frame.has("sheetIdx") or not frame.has("subsprites"):
			push_error("Invalid frame %d in %s" % [frame_index, metadata_path])
			return {}
		var sheet_index := int(frame["sheetIdx"])
		if not sheet_cache.has(sheet_index):
			var single_sheet := String(frame_set.get("single_sheet", ""))
			var sheet_relative := single_sheet if not single_sheet.is_empty() else "sheet/%d.png" % sheet_index
			var sheet_path := source_directory.path_join(sheet_relative)
			var sheet := Image.load_from_file(sheet_path)
			if sheet == null or sheet.is_empty():
				push_error("Cannot load metasprite sheet: %s" % sheet_path)
				return {}
			sheet.convert(Image.FORMAT_RGBA8)
			_key_transparency(sheet, transparent_key)
			if String(frame_set.get("palette_variant", "")) == "charge_full":
				_remap_charge_palette(sheet)
			sheet_cache[sheet_index] = sheet
			var sheet_sha256 := FileAccess.get_sha256(sheet_path)
			sheet_manifest.append({
				"index": sheet_index,
				"file": sheet_relative,
				"width": sheet.get_width(),
				"height": sheet.get_height(),
				"sha256": sheet_sha256,
			})
			source_hash_lines.append("%s  %s" % [sheet_sha256, sheet_relative])

		var canvas := Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0, 0, 0, 0))
		var subsprites: Array = frame["subsprites"]
		for reverse_index in range(subsprites.size() - 1, -1, -1):
			var subsprite: Dictionary = subsprites[reverse_index]
			if not _render_subsprite(
				canvas,
				sheet_cache[sheet_index] as Image,
				subsprite,
				metadata_path,
				canvas_size,
				sprite_pivot
			):
				return {}

		var reference_filename := "%s_%02d.png" % [output_name, frame_index]
		var reference_path := reference_output.path_join(reference_filename)
		var save_error := canvas.save_png(reference_path)
		if save_error != OK:
			push_error("Cannot save rendered frame: %s" % reference_path)
			return {}
		var frame_sha256 := FileAccess.get_sha256(reference_path)
		reference_hash_lines.append("%s  %s" % [frame_sha256, reference_filename])
		frame_manifest.append({
			"index": frame_index,
			"file": reference_filename,
			"sheet_index": sheet_index,
			"subsprite_count": subsprites.size(),
			"opaque_bounds": _alpha_bounds(canvas),
			"sha256": frame_sha256,
		})

		if not runtime_name.is_empty():
			var runtime_filename := "%s_%02d.png" % [runtime_name, frame_index]
			var runtime_path := runtime_output.path_join(runtime_filename)
			if not _copy_file_exact(reference_path, runtime_path):
				return {}
			var runtime_sha256 := FileAccess.get_sha256(runtime_path)
			if runtime_sha256 != frame_sha256:
				push_error("Runtime mirror hash mismatch: %s" % runtime_path)
				return {}
			runtime_hash_lines.append("%s  %s" % [runtime_sha256, runtime_filename])
			runtime_manifest.append({
				"index": frame_index,
				"file": runtime_filename,
				"sha256": runtime_sha256,
			})

	var set_manifest := {
		"name": output_name,
		"category": String(frame_set["category"]),
		"source_relative": source_relative,
		"metasprite_label": String(metadata.get("label", "")),
		"metasprite_sha256": FileAccess.get_sha256(metadata_path),
		"sequence_label": String(sequence.get("label", "")),
		"sequence_sha256": FileAccess.get_sha256(sequence_path),
		"sequence_count": sequence_tracks.size(),
		"sequence_tracks": sequence_tracks,
		"render": {
			"canvas": {"width": canvas_size.x, "height": canvas_size.y},
			"pivot": {"x": sprite_pivot.x, "y": sprite_pivot.y},
		},
		"transparent_key_rgb": transparent_key_rgb,
		"palette_variant": String(frame_set.get("palette_variant", "source")),
		"frame_count": frames.size(),
		"source_sheets": sheet_manifest,
		"source_sha256": _hash_lines(source_hash_lines),
		"frames": frame_manifest,
		"frames_sha256": _hash_lines(reference_hash_lines),
		"runtime_mirror": null,
	}
	if not runtime_name.is_empty():
		set_manifest["runtime_mirror"] = {
			"name": runtime_name,
			"frame_count": runtime_manifest.size(),
			"frames": runtime_manifest,
			"frames_sha256": _hash_lines(runtime_hash_lines),
		}
	return {
		"manifest": set_manifest,
		"reference_frame_count": frames.size(),
		"runtime_frame_count": runtime_manifest.size(),
		"reference_hash_lines": reference_hash_lines,
		"runtime_hash_lines": runtime_hash_lines,
	}


func _canvas_size_for(frame_set: Dictionary) -> Vector2i:
	match String(frame_set["category"]):
		"saber_effect", "charge_effect":
			return EFFECT_CANVAS_SIZE
		"buster_projectile":
			return PROJECTILE_CANVAS_SIZE
	return CANVAS_SIZE


func _pivot_for(frame_set: Dictionary) -> Vector2i:
	match String(frame_set["category"]):
		"saber_effect", "charge_effect":
			return EFFECT_PIVOT
		"buster_projectile":
			return PROJECTILE_PIVOT
	return ACTOR_PIVOT


func _read_json_dictionary(path: String, required_key: String) -> Dictionary:
	var input_file := FileAccess.open(path, FileAccess.READ)
	if input_file == null:
		push_error("Missing JSON source: %s" % path)
		return {}
	var json_text := input_file.get_as_text()
	input_file.close()
	var parsed: Variant = JSON.parse_string(json_text)
	if not parsed is Dictionary or not parsed.has(required_key) or not parsed[required_key] is Array:
		push_error("Invalid JSON source: %s" % path)
		return {}
	return parsed


func _validate_sequence(tracks: Array, frame_count: int, path: String) -> bool:
	for track_index in tracks.size():
		if not tracks[track_index] is Array:
			push_error("Invalid sequence track %d in %s" % [track_index, path])
			return false
		var track: Array = tracks[track_index]
		for step_index in track.size():
			if not track[step_index] is Dictionary:
				push_error("Invalid sequence step %d:%d in %s" % [track_index, step_index, path])
				return false
			var step: Dictionary = track[step_index]
			if not step.has("frameIdx") or not step.has("duration"):
				push_error("Incomplete sequence step %d:%d in %s" % [track_index, step_index, path])
				return false
			var frame_index := int(step["frameIdx"])
			var duration := int(step["duration"])
			if duration == 255:
				if step_index != track.size() - 1:
					push_error("AC_END must terminate track %d in %s" % [track_index, path])
					return false
				continue
			if duration == 254:
				if step_index != track.size() - 1 or frame_index < 0 or frame_index >= step_index:
					push_error("Invalid AC_GOTO in track %d of %s" % [track_index, path])
					return false
				continue
			if frame_index < 0 or frame_index >= frame_count or duration <= 0 or duration >= 254:
				push_error("Out-of-range sequence step %d:%d in %s" % [track_index, step_index, path])
				return false
	return true


func _render_subsprite(
	canvas: Image,
	sheet: Image,
	data: Dictionary,
	source_path: String,
	canvas_size: Vector2i,
	sprite_pivot: Vector2i
) -> bool:
	if not data.has("size") or not data.has("tileNum") or not data.has("x") or not data.has("y"):
		push_error("Incomplete subsprite in %s" % source_path)
		return false
	var size_data: Array = data["size"]
	if size_data.size() != 2:
		push_error("Invalid subsprite size in %s" % source_path)
		return false
	var sprite_size := Vector2i(int(size_data[0]), int(size_data[1]))
	if sprite_size.x <= 0 or sprite_size.y <= 0 or sprite_size.x % 8 != 0 or sprite_size.y % 8 != 0:
		push_error("Non-tile-aligned subsprite in %s" % source_path)
		return false

	var destination := sprite_pivot + Vector2i(int(data["x"]), int(data["y"]))
	if destination.x < 0 or destination.y < 0 \
			or destination.x + sprite_size.x > canvas_size.x \
			or destination.y + sprite_size.y > canvas_size.y:
		push_error(
			"Subsprite would clip the %dx%d canvas in %s"
			% [canvas_size.x, canvas_size.y, source_path]
		)
		return false

	if sheet.get_width() % 8 != 0 or sheet.get_height() % 8 != 0:
		push_error("Sheet is not tile-aligned in %s" % source_path)
		return false
	var object_image := Image.create_empty(sprite_size.x, sprite_size.y, false, Image.FORMAT_RGBA8)
	object_image.fill(Color(0, 0, 0, 0))
	var source_tiles_wide := sheet.get_width() / 8
	var source_tiles_high := sheet.get_height() / 8
	var object_tiles_wide := sprite_size.x / 8
	var object_tiles_high := sprite_size.y / 8
	var first_tile := int(data["tileNum"])
	for tile_y in object_tiles_high:
		for tile_x in object_tiles_wide:
			var tile_index := first_tile + tile_y * object_tiles_wide + tile_x
			var source_tile := Vector2i(tile_index % source_tiles_wide, tile_index / source_tiles_wide)
			if source_tile.y < 0 or source_tile.y >= source_tiles_high:
				push_error("Subsprite tile exceeds sheet bounds in %s" % source_path)
				return false
			object_image.blit_rect(
				sheet,
				Rect2i(source_tile * 8, Vector2i(8, 8)),
				Vector2i(tile_x, tile_y) * 8
			)
	if bool(data.get("xflip", false)):
		object_image.flip_x()
	if bool(data.get("yflip", false)):
		object_image.flip_y()
	canvas.blend_rect(object_image, Rect2i(Vector2i.ZERO, sprite_size), destination)
	return true


func _key_transparency(image: Image, transparent_key: Color = TRANSPARENT_KEY) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.is_equal_approx(transparent_key):
				image.set_pixel(x, y, Color(color.r, color.g, color.b, 0.0))


func _remap_charge_palette(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a <= 0.0:
				continue
			for palette_index in CHARGE_SEMI_PALETTE.size():
				var source_rgb: Array = CHARGE_SEMI_PALETTE[palette_index]
				var source_color := Color8(int(source_rgb[0]), int(source_rgb[1]), int(source_rgb[2]))
				if not color.is_equal_approx(source_color):
					continue
				var target_rgb: Array = CHARGE_FULL_PALETTE[palette_index]
				image.set_pixel(
					x,
					y,
					Color8(int(target_rgb[0]), int(target_rgb[1]), int(target_rgb[2]), 255)
				)
				break


func _alpha_bounds(image: Image) -> Dictionary:
	var minimum := Vector2i(image.get_width(), image.get_height())
	var maximum := Vector2i(-1, -1)
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				minimum.x = mini(minimum.x, x)
				minimum.y = mini(minimum.y, y)
				maximum.x = maxi(maximum.x, x)
				maximum.y = maxi(maximum.y, y)
	if maximum.x < minimum.x or maximum.y < minimum.y:
		return {"x": 0, "y": 0, "width": 0, "height": 0}
	return {
		"x": minimum.x,
		"y": minimum.y,
		"width": maximum.x - minimum.x + 1,
		"height": maximum.y - minimum.y + 1,
	}


func _copy_file_exact(source_path: String, destination_path: String) -> bool:
	var source_file := FileAccess.open(source_path, FileAccess.READ)
	if source_file == null:
		push_error("Cannot read generated reference frame: %s" % source_path)
		return false
	var bytes := source_file.get_buffer(source_file.get_length())
	source_file.close()
	var destination_file := FileAccess.open(destination_path, FileAccess.WRITE)
	if destination_file == null:
		push_error("Cannot write runtime mirror frame: %s" % destination_path)
		return false
	destination_file.store_buffer(bytes)
	destination_file.close()
	return true


func _hash_lines(lines: PackedStringArray) -> String:
	var sorted_lines := lines.duplicate()
	sorted_lines.sort()
	var context := HashingContext.new()
	var start_error := context.start(HashingContext.HASH_SHA256)
	if start_error != OK:
		push_error("Cannot initialize SHA-256 context")
		return ""
	context.update(("\n".join(sorted_lines) + "\n").to_utf8_buffer())
	return context.finish().hex_encode()
