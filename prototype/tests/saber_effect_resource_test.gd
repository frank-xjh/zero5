extends SceneTree

const PRIVATE_ZERO_SPRITES := preload("res://scripts/private_zero_sprite_set.gd")

const MANIFEST_PATH := "res://assets_local/zero_mmz3/oam_reference/manifest.json"
const REFERENCE_FRAME_ROOT := "res://assets_local/zero_mmz3/oam_reference/frames"
const FRAME_ROOT := "res://assets_local/zero_mmz3/frames"
const RESOURCE_ROOT := "res://assets_local/zero_mmz3/resources/saber_effects"
const CATALOG_PATH := RESOURCE_ROOT + "/catalog.json"
const EFFECT_CANVAS_SIZE := Vector2i(160, 128)
const EFFECT_PIVOT := Vector2i(80, 96)
const SOURCE_FACING_LEFT := -1

const RESOURCE_IDS := [
	"saber_1",
	"saber_2",
	"saber_3",
	"saber_charge",
	"saber_walk",
	"saber_dash",
	"saber_air",
	"saber_air_end",
	"saber_air_charge",
	"saber_wall",
	"saber_wall_charge",
]
const EFFECT_SET_NAMES := [
	"saber_1_effect",
	"saber_2_effect",
	"saber_3_effect",
	"saber_charge_effect",
	"saber_walk_effect",
	"saber_dash_effect",
	"saber_air_effect",
	"saber_wall_effect",
]
const EXPECTED_MOTIONS := {
	"saber_1": {
		"motion_id": 88,
		"source_motion": "DM088_TRIPLE_SLASH_1",
		"source_submotion": 0,
		"source_set": "saber_1_effect",
		"frame_count": 8,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 5, 5, 6, 6, 7, 7],
	},
	"saber_2": {
		"motion_id": 89,
		"source_motion": "DM089_TRIPLE_SLASH_2",
		"source_submotion": 0,
		"source_set": "saber_2_effect",
		"frame_count": 8,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 1, 3, 3, 4, 4, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7],
	},
	"saber_3": {
		"motion_id": 90,
		"source_motion": "DM090_TRIPLE_SLASH_3",
		"source_submotion": 0,
		"source_set": "saber_3_effect",
		"frame_count": 12,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 0, 1, 1, 2, 2, 3, 3, 4, 5, 6, 6, 8, 8, 9, 9, 9, 9, 10, 10, 10, 10, 11, 11, 11, 11],
	},
	"saber_charge": {
		"motion_id": 94,
		"source_motion": "DM094_SABER_CHARGE",
		"source_submotion": 0,
		"source_set": "saber_charge_effect",
		"frame_count": 9,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 0, 1, 1, 1, 1, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 2, 2],
	},
	"saber_walk": {
		"motion_id": 95,
		"source_motion": "DM095_SABER_WALK",
		"source_submotion": 0,
		"source_set": "saber_walk_effect",
		"frame_count": 7,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6],
	},
	"saber_dash": {
		"motion_id": 96,
		"source_motion": "DM096_SABER_DASH",
		"source_submotion": 0,
		"source_set": "saber_dash_effect",
		"frame_count": 7,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 1, 2, 2, 3, 3, 4, 4, 4, 4, 5, 5, 6, 6],
	},
	"saber_air": {
		"motion_id": 98,
		"source_motion": "DM098_SABER_CHARGE",
		"source_submotion": 0,
		"source_set": "saber_air_effect",
		"frame_count": 16,
		"delay": 2,
		"loop_start": 6,
		"track": [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6],
	},
	"saber_air_end": {
		"motion_id": 98,
		"source_motion": "DM098_SABER_CHARGE",
		"source_submotion": 1,
		"source_set": "saber_air_effect",
		"frame_count": 16,
		"delay": 0,
		"loop_start": -1,
		"track": [7, 7, 8, 8, 8, 8],
	},
	"saber_air_charge": {
		"motion_id": 98,
		"source_motion": "DM098_SABER_CHARGE",
		"source_submotion": 2,
		"source_set": "saber_air_effect",
		"frame_count": 16,
		"delay": 0,
		"loop_start": -1,
		"track": [9, 9, 9, 9, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15],
	},
	"saber_wall": {
		"motion_id": 101,
		"source_motion": "DM101_SABER_CHARGE_AIR",
		"source_submotion": 0,
		"source_set": "saber_wall_effect",
		"frame_count": 14,
		"delay": 0,
		"loop_start": -1,
		"track": [8, 9, 10, 10, 11, 11, 12, 12, 13, 13],
	},
	"saber_wall_charge": {
		"motion_id": 101,
		"source_motion": "DM101_SABER_CHARGE_AIR",
		"source_submotion": 1,
		"source_set": "saber_wall_effect",
		"frame_count": 14,
		"delay": 0,
		"loop_start": -1,
		"track": [0, 0, 0, 0, 0, 0, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 1, 1],
	},
}
const EXPECTED_VISUAL_MAP := {
	"saber_1": "saber_1",
	"saber_2": "saber_2",
	"saber_3": "saber_3",
	"saber_charge": "saber_charge",
	"saber_run_1": "saber_walk",
	"saber_run_2": "saber_walk",
	"saber_dash": "saber_dash",
	"saber_air": "saber_air",
	"saber_air_hold": "saber_air",
	"saber_air_end": "saber_air_end",
	"saber_air_charge": "saber_air_charge",
	"saber_wall": "saber_wall",
	"saber_wall_charge": "saber_wall_charge",
}

var failures := 0
var manifest: Dictionary = {}
var catalog: Dictionary = {}
var sets_by_name: Dictionary = {}
var catalog_by_id: Dictionary = {}
var motions_by_id: Dictionary = {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if _load_inputs():
		_test_catalog_and_manifest_hash()
		_test_motion_resources()
		_test_rendered_effect_frames()
		_test_air_motion_semantics()
		_test_private_sprite_set_mapping()
	_finish()


func _load_inputs() -> bool:
	manifest = _read_json(MANIFEST_PATH)
	catalog = _read_json(CATALOG_PATH)
	_check(not manifest.is_empty(), "RMZ3 OAM manifest loads")
	_check(not catalog.is_empty(), "Saber effect Resource catalog loads")
	if manifest.is_empty() or catalog.is_empty():
		return false
	for set_value: Variant in manifest.get("sets", []):
		if set_value is Dictionary:
			var set_data: Dictionary = set_value
			sets_by_name[String(set_data.get("name", ""))] = set_data
	for entry_value: Variant in catalog.get("resources", []):
		if entry_value is Dictionary:
			var entry: Dictionary = entry_value
			catalog_by_id[String(entry.get("id", ""))] = entry
	for resource_id: String in RESOURCE_IDS:
		var resource_path := "%s/%s.tres" % [RESOURCE_ROOT, resource_id]
		var motion = ResourceLoader.load(
			resource_path,
			"RmzSpriteMotion",
			ResourceLoader.CACHE_MODE_IGNORE
		)
		_check(motion != null, "Resource loads: %s" % resource_id)
		if motion != null:
			motions_by_id[resource_id] = motion
	return motions_by_id.size() == RESOURCE_IDS.size()


func _test_catalog_and_manifest_hash() -> void:
	var manifest_sha256 := FileAccess.get_sha256(MANIFEST_PATH)
	_check(String(manifest.get("schema", "")) == "rmz3-zero-oam-reference/v1", "render manifest schema matches")
	_check(String(catalog.get("schema", "")) == "rmz3-saber-effect-library/v1", "effect catalog schema matches")
	_check(int(catalog.get("resource_count", -1)) == RESOURCE_IDS.size(), "catalog declares all eleven Resources")
	_check(catalog_by_id.size() == RESOURCE_IDS.size(), "catalog contains eleven unique Resource IDs")
	_check(String(catalog.get("source_manifest", "")) == MANIFEST_PATH, "catalog names the loaded source manifest")
	_check(
		String(catalog.get("source_manifest_sha256", "")) == manifest_sha256,
		"catalog SHA-256 pins the current source manifest"
	)
	var resource_hash_mismatches := PackedStringArray()
	for resource_id: String in RESOURCE_IDS:
		var motion = motions_by_id[resource_id]
		if motion.source_manifest_sha256 != manifest_sha256:
			resource_hash_mismatches.append(resource_id)
	_check(
		resource_hash_mismatches.is_empty(),
		"all Resources pin the current manifest SHA-256%s"
		% _failure_suffix(resource_hash_mismatches)
	)


func _test_motion_resources() -> void:
	for resource_id: String in RESOURCE_IDS:
		var expected: Dictionary = EXPECTED_MOTIONS[resource_id]
		var motion = motions_by_id[resource_id]
		var catalog_entry: Dictionary = catalog_by_id.get(resource_id, {})
		var source_set_name := String(expected["source_set"])
		var set_data: Dictionary = sets_by_name.get(source_set_name, {})
		var expected_track := PackedInt32Array(expected["track"])
		_check(motion.validate(), "%s validates as RmzSpriteMotion" % resource_id)
		_check(String(motion.resource_id) == resource_id, "%s retains its Resource ID" % resource_id)
		_check(
			motion.motion_id == int(expected["motion_id"])
				and motion.source_motion == String(expected["source_motion"])
				and motion.source_submotion == int(expected["source_submotion"])
				and motion.source_set == source_set_name,
			"%s source motion metadata is exact" % resource_id
		)
		_check(
			motion.frames.size() == int(expected["frame_count"])
				and motion.pivot == EFFECT_PIVOT
				and motion.source_facing == SOURCE_FACING_LEFT,
			"%s frame count, pivot, and source facing are exact" % resource_id
		)
		_check(
			motion.display_delay_ticks == int(expected["delay"])
				and motion.loop_start_tick == int(expected["loop_start"])
				and motion.duration() == int(expected["delay"]) + expected_track.size(),
			"%s delay, loop point, and duration are exact" % resource_id
		)
		_check(motion.tick_track == expected_track, "%s expanded Tick track is exact" % resource_id)
		_check(not catalog_entry.is_empty(), "%s has a catalog entry" % resource_id)
		if not catalog_entry.is_empty():
			_check(
				int(catalog_entry.get("motion_id", -1)) == motion.motion_id
					and String(catalog_entry.get("source_motion", "")) == motion.source_motion
					and int(catalog_entry.get("source_submotion", -1)) == motion.source_submotion
					and String(catalog_entry.get("source_set", "")) == motion.source_set
					and int(catalog_entry.get("frame_count", -1)) == motion.frames.size()
					and int(catalog_entry.get("expanded_track_ticks", -1)) == motion.tick_track.size()
					and int(catalog_entry.get("total_intro_ticks", -1)) == motion.duration()
					and int(catalog_entry.get("loop_start_tick", -2)) == motion.loop_start_tick,
				"%s catalog metadata matches its Resource" % resource_id
			)
		_check(not set_data.is_empty(), "%s source set exists in the manifest" % resource_id)
		if set_data.is_empty():
			continue
		var runtime_mirror: Dictionary = set_data.get("runtime_mirror", {})
		_check(
			int(runtime_mirror.get("frame_count", -1)) == motion.frames.size(),
			"%s frame count matches its manifest runtime mirror" % resource_id
		)
		var source_tracks: Array = set_data.get("sequence_tracks", [])
		var submotion: int = int(motion.source_submotion)
		_check(submotion >= 0 and submotion < source_tracks.size(), "%s source submotion exists" % resource_id)
		if submotion >= 0 and submotion < source_tracks.size():
			var expanded := _expand_source_track(source_tracks[submotion] as Array)
			_check(
				expanded.get("track", PackedInt32Array()) == expected_track
					and int(expanded.get("loop_start", -2)) == motion.loop_start_tick,
				"%s Tick track agrees with the raw manifest sequence" % resource_id
			)
		var runtime_name := String(runtime_mirror.get("name", ""))
		var texture_path_mismatches := PackedStringArray()
		for frame_index in motion.frames.size():
			var expected_path := "%s/%s_%02d.png" % [FRAME_ROOT, runtime_name, frame_index]
			if motion.frames[frame_index] == null \
					or motion.frames[frame_index].resource_path != expected_path \
					or motion.frames[frame_index].get_size() != Vector2(EFFECT_CANVAS_SIZE):
				texture_path_mismatches.append(str(frame_index))
		_check(
			texture_path_mismatches.is_empty(),
			"%s textures point to its 160x128 runtime frames%s"
			% [resource_id, _failure_suffix(texture_path_mismatches)]
		)


func _test_rendered_effect_frames() -> void:
	var metadata_errors := PackedStringArray()
	var hash_errors := PackedStringArray()
	var image_errors := PackedStringArray()
	var transparent_key_errors := PackedStringArray()
	var bounds_errors := PackedStringArray()
	var edge_errors := PackedStringArray()
	var opaque_black_errors := PackedStringArray()
	var checked_frame_count := 0
	for set_name: String in EFFECT_SET_NAMES:
		var set_data: Dictionary = sets_by_name.get(set_name, {})
		if set_data.is_empty():
			metadata_errors.append(set_name + ":missing")
			continue
		var render_data: Dictionary = set_data.get("render", {})
		var canvas_data: Dictionary = render_data.get("canvas", {})
		var pivot_data: Dictionary = render_data.get("pivot", {})
		var transparent_key: Array = set_data.get("transparent_key_rgb", [])
		if String(set_data.get("category", "")) != "saber_effect" \
				or Vector2i(int(canvas_data.get("width", 0)), int(canvas_data.get("height", 0))) != EFFECT_CANVAS_SIZE \
				or Vector2i(int(pivot_data.get("x", 0)), int(pivot_data.get("y", 0))) != EFFECT_PIVOT:
			metadata_errors.append(set_name)
		if not _is_black_rgb_key(transparent_key):
			transparent_key_errors.append(set_name)
		var reference_frames: Array = set_data.get("frames", [])
		var runtime_mirror: Dictionary = set_data.get("runtime_mirror", {})
		var runtime_frames: Array = runtime_mirror.get("frames", [])
		if reference_frames.size() != runtime_frames.size():
			metadata_errors.append(set_name + ":frame-count")
			continue
		for frame_index in reference_frames.size():
			checked_frame_count += 1
			var reference_entry: Dictionary = reference_frames[frame_index]
			var runtime_entry: Dictionary = runtime_frames[frame_index]
			var reference_path := REFERENCE_FRAME_ROOT.path_join(String(reference_entry.get("file", "")))
			var runtime_path := FRAME_ROOT.path_join(String(runtime_entry.get("file", "")))
			var label := "%s:%02d" % [set_name, frame_index]
			if not FileAccess.file_exists(reference_path) \
					or FileAccess.get_sha256(reference_path) != String(reference_entry.get("sha256", "")) \
					or not FileAccess.file_exists(runtime_path) \
					or FileAccess.get_sha256(runtime_path) != String(runtime_entry.get("sha256", "")) \
					or String(reference_entry.get("sha256", "")) != String(runtime_entry.get("sha256", "")):
				hash_errors.append(label)
				continue
			var image := Image.load_from_file(ProjectSettings.globalize_path(runtime_path))
			if image == null or image.is_empty() or image.get_size() != EFFECT_CANVAS_SIZE:
				image_errors.append(label)
				continue
			if not _is_transparent_black(image.get_pixel(0, 0)):
				transparent_key_errors.append(label)
			if _has_opaque_black(image):
				opaque_black_errors.append(label)
			var actual_bounds := _alpha_bounds(image)
			var expected_bounds := _bounds_from_dictionary(reference_entry.get("opaque_bounds", {}))
			if actual_bounds != expected_bounds:
				bounds_errors.append(label)
			if not _transparent_border(image) or not _bounds_have_clear_margin(actual_bounds, image.get_size()):
				edge_errors.append(label)
	_check(metadata_errors.is_empty(), "all effect sets declare 160x128 canvas and (80,96) pivot%s" % _failure_suffix(metadata_errors))
	_check(transparent_key_errors.is_empty(), "all effect sets and frames use transparent black%s" % _failure_suffix(transparent_key_errors))
	_check(hash_errors.is_empty(), "all reference/runtime PNG hashes match the manifest%s" % _failure_suffix(hash_errors))
	_check(image_errors.is_empty(), "all effect PNGs decode as 160x128 images%s" % _failure_suffix(image_errors))
	_check(bounds_errors.is_empty(), "all alpha bounds match the manifest%s" % _failure_suffix(bounds_errors))
	_check(edge_errors.is_empty(), "all non-empty effects retain a transparent margin without edge clipping%s" % _failure_suffix(edge_errors))
	_check(opaque_black_errors.is_empty(), "no keyed black background remains opaque%s" % _failure_suffix(opaque_black_errors))
	_check(checked_frame_count == 81, "all 81 unique Saber effect frames are checked")


func _test_air_motion_semantics() -> void:
	var air = motions_by_id["saber_air"]
	var air_end = motions_by_id["saber_air_end"]
	var charged_air = motions_by_id["saber_air_charge"]
	_check(
		air.display_delay_ticks == 2
			and air.frame_index_at_tick(0) == -1
			and air.frame_index_at_tick(1) == -1
			and air.texture_at_tick(1) == null
			and air.frame_index_at_tick(2) == 0,
		"ordinary aerial Saber preserves its two-Tick display delay"
	)
	_check(
		air.loop_start_tick == 6
			and air.duration() == 14
			and air.frame_index_at_tick(8) == 4
			and air.frame_index_at_tick(14) == 4
			and air.frame_index_at_tick(18) == 6
			and not air.is_finished_at_tick(140),
		"ordinary aerial Saber loops frames 4-6 after its intro"
	)
	_check(
		air_end.tick_track == PackedInt32Array([7, 7, 8, 8, 8, 8])
			and air_end.frame_index_at_tick(5) == 8
			and air_end.frame_index_at_tick(6) == -1
			and air_end.is_finished_at_tick(6),
		"aerial end submotion terminates after six Ticks"
	)
	_check(
		charged_air.duration() == 18
			and charged_air.frame_index_at_tick(17) == 15
			and charged_air.frame_index_at_tick(18) == -1
			and charged_air.is_finished_at_tick(18),
		"charged aerial source submotion terminates before its runtime handoff"
	)


func _test_private_sprite_set_mapping() -> void:
	var sprites = PRIVATE_ZERO_SPRITES.new()
	_check(sprites.load_frames(), "PrivateZeroSpriteSet loads its complete private frame library")
	_check(sprites.saber_effect_resources_available, "PrivateZeroSpriteSet accepts all eleven manifest-pinned Resources")
	_check(sprites.saber_effect_motions.size() == RESOURCE_IDS.size(), "PrivateZeroSpriteSet retains eleven Saber Resources")
	for resource_id: String in RESOURCE_IDS:
		var mapped_motion = sprites.saber_effect_resource_for_id(resource_id)
		_check(
			mapped_motion != null and String(mapped_motion.resource_id) == resource_id,
			"PrivateZeroSpriteSet exposes Resource ID %s" % resource_id
		)
	for visual_kind: String in EXPECTED_VISUAL_MAP:
		var expected_resource_id := String(EXPECTED_VISUAL_MAP[visual_kind])
		var sample_tick := 2 if visual_kind == "saber_air" else 0
		var pose: Dictionary = sprites.saber_effect_pose_data_for(visual_kind, sample_tick)
		_check(sprites.has_saber_effect_for_visual(visual_kind), "%s has an effect mapping" % visual_kind)
		_check(
			String(pose.get("resource_id", "")) == expected_resource_id
				and int(pose.get("frame", -1)) >= 0
				and pose.get("texture") != null
				and pose.get("pivot") == EFFECT_PIVOT
				and int(pose.get("source_facing", 0)) == SOURCE_FACING_LEFT,
			"%s resolves to %s with reusable draw metadata" % [visual_kind, expected_resource_id]
		)
	_check(sprites.has_saber_effect_for_visual("saber_air_end"), "aerial end is an explicit reusable visual phase")
	_check(not sprites.has_saber_effect_for_visual("unknown_saber"), "unknown Saber visual has no accidental mapping")
	_check(sprites.saber_effect_pose_data_for("unknown_saber", 0).is_empty(), "unknown Saber visual returns no pose")
	var walk_pose: Dictionary = sprites.saber_walk_effect_pose_data_for(0)
	_check(
		String(walk_pose.get("resource_id", "")) == "saber_walk" and int(walk_pose.get("frame", -1)) == 0,
		"legacy walking Saber accessor delegates to the reusable Resource"
	)
	var charged_last: Dictionary = sprites.saber_effect_pose_data_for("saber_air_charge", 17)
	var charged_handoff: Dictionary = sprites.saber_effect_pose_data_for("saber_air_charge", 18)
	var charged_end_start: Dictionary = sprites.saber_effect_pose_data_for("saber_air_charge", 19)
	var charged_end_last: Dictionary = sprites.saber_effect_pose_data_for("saber_air_charge", 24)
	var aerial_open_last: Dictionary = sprites.saber_effect_pose_data_for("saber_air", 9)
	var aerial_hold_start: Dictionary = sprites.saber_effect_pose_data_for("saber_air_hold", 0)
	var aerial_hold_loop: Dictionary = sprites.saber_effect_pose_data_for("saber_air_hold", 6)
	var aerial_end_start: Dictionary = sprites.saber_effect_pose_data_for("saber_air_end", 0)
	var aerial_end_last: Dictionary = sprites.saber_effect_pose_data_for("saber_air_end", 5)
	var aerial_finished: Dictionary = sprites.saber_effect_pose_data_for("saber_air_end", 6)
	_check(
		String(charged_last.get("resource_id", "")) == "saber_air_charge"
			and int(charged_last.get("source_tick", -1)) == 17
			and int(charged_last.get("frame", -1)) == 15,
		"charged aerial visual uses submotion 2 through its final Tick"
	)
	_check(
		String(charged_handoff.get("resource_id", "")) == "saber_air"
			and int(charged_handoff.get("source_tick", -1)) == 8
			and int(charged_handoff.get("frame", -1)) == 4
			and charged_handoff.get("texture") != null,
		"charged aerial visual hands off to the ordinary aerial loop at Tick 18"
	)
	_check(
		String(charged_end_start.get("resource_id", "")) == "saber_air_end"
			and int(charged_end_start.get("source_tick", -1)) == 0
			and int(charged_end_start.get("frame", -1)) == 7
			and String(charged_end_last.get("resource_id", "")) == "saber_air_end"
			and int(charged_end_last.get("source_tick", -1)) == 5
			and int(charged_end_last.get("frame", -1)) == 8,
		"charged aerial visual plays all six ending Ticks after its bridge"
	)
	_check(
		String(aerial_open_last.get("resource_id", "")) == "saber_air"
			and int(aerial_open_last.get("frame", -1)) == 4
			and String(aerial_hold_start.get("resource_id", "")) == "saber_air"
			and int(aerial_hold_start.get("source_tick", -1)) == 8
			and int(aerial_hold_start.get("frame", -1)) == 4
			and int(aerial_hold_loop.get("source_tick", -1)) == 14
			and int(aerial_hold_loop.get("frame", -1)) == 4
			and String(aerial_end_start.get("resource_id", "")) == "saber_air_end"
			and int(aerial_end_start.get("source_tick", -1)) == 0
			and int(aerial_end_start.get("frame", -1)) == 7
			and int(aerial_end_last.get("source_tick", -1)) == 5
			and int(aerial_end_last.get("frame", -1)) == 8
			and bool(aerial_finished.get("available", false))
			and int(aerial_finished.get("frame", 0)) == -1
			and aerial_finished.get("texture") == null,
		"ordinary aerial open, hold loop, and ending submotion remain explicit visual phases"
	)
	var saved_end = sprites.saber_effect_motions["saber_air_end"]
	sprites.saber_effect_motions.erase("saber_air_end")
	_check(
		sprites.has_saber_effect_for_visual("saber_air")
			and sprites.has_saber_effect_for_visual("saber_air_hold")
			and not sprites.has_saber_effect_for_visual("saber_air_end")
			and not sprites.has_saber_effect_for_visual("saber_air_charge"),
		"ordinary aerial open/hold stay usable while end-dependent phases report the missing Resource"
	)
	sprites.saber_effect_motions["saber_air_end"] = saved_end
	var saved_air = sprites.saber_effect_motions["saber_air"]
	sprites.saber_effect_motions.erase("saber_air")
	_check(
		not sprites.has_saber_effect_for_visual("saber_air")
			and not sprites.has_saber_effect_for_visual("saber_air_hold")
			and sprites.has_saber_effect_for_visual("saber_air_end")
			and not sprites.has_saber_effect_for_visual("saber_air_charge"),
		"aerial open, hold, and charged availability includes the ordinary-loop dependency"
	)
	sprites.saber_effect_motions["saber_air"] = saved_air


func _expand_source_track(commands: Array) -> Dictionary:
	var track := PackedInt32Array()
	var command_tick_starts := PackedInt32Array()
	var loop_start := -1
	var found_control := false
	for command_index in commands.size():
		var command: Dictionary = commands[command_index]
		command_tick_starts.append(track.size())
		var frame_index := int(command.get("frameIdx", -1))
		var command_duration := int(command.get("duration", 0))
		if command_duration == 255:
			found_control = true
			break
		if command_duration == 254:
			if frame_index >= 0 and frame_index < command_index:
				loop_start = command_tick_starts[frame_index]
			found_control = true
			break
		for _tick in command_duration:
			track.append(frame_index)
	return {"track": track, "loop_start": loop_start, "found_control": found_control}


func _read_json(path: String) -> Dictionary:
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null:
		return {}
	var parsed: Variant = JSON.parse_string(input.get_as_text())
	input.close()
	return parsed if parsed is Dictionary else {}


func _bounds_from_dictionary(value: Variant) -> Rect2i:
	if not value is Dictionary:
		return Rect2i()
	var bounds: Dictionary = value
	return Rect2i(
		int(bounds.get("x", 0)),
		int(bounds.get("y", 0)),
		int(bounds.get("width", 0)),
		int(bounds.get("height", 0))
	)


func _alpha_bounds(image: Image) -> Rect2i:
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
		return Rect2i()
	return Rect2i(minimum, maximum - minimum + Vector2i.ONE)


func _is_transparent_black(color: Color) -> bool:
	return color.a == 0.0 and color.r == 0.0 and color.g == 0.0 and color.b == 0.0


func _is_black_rgb_key(value: Variant) -> bool:
	if not value is Array:
		return false
	var channels: Array = value
	return channels.size() == 3 \
		and int(channels[0]) == 0 \
		and int(channels[1]) == 0 \
		and int(channels[2]) == 0


func _has_opaque_black(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a > 0.0 and color.r == 0.0 and color.g == 0.0 and color.b == 0.0:
				return true
	return false


func _transparent_border(image: Image) -> bool:
	var last_x := image.get_width() - 1
	var last_y := image.get_height() - 1
	for x in image.get_width():
		if image.get_pixel(x, 0).a > 0.0 or image.get_pixel(x, last_y).a > 0.0:
			return false
	for y in image.get_height():
		if image.get_pixel(0, y).a > 0.0 or image.get_pixel(last_x, y).a > 0.0:
			return false
	return true


func _bounds_have_clear_margin(bounds: Rect2i, image_size: Vector2i) -> bool:
	if not bounds.has_area():
		return true
	return bounds.position.x > 0 \
		and bounds.position.y > 0 \
		and bounds.position.x + bounds.size.x < image_size.x \
		and bounds.position.y + bounds.size.y < image_size.y


func _failure_suffix(items: PackedStringArray) -> String:
	return "" if items.is_empty() else " (" + ", ".join(items) + ")"


func _finish() -> void:
	if failures == 0:
		print("SABER_EFFECT_RESOURCE_TEST: PASS")
		quit(0)
	else:
		push_error("SABER_EFFECT_RESOURCE_TEST: %d failure(s)" % failures)
		quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
