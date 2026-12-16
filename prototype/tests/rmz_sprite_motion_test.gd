extends SceneTree

const RMZ_SPRITE_MOTION := preload("res://scripts/rmz_sprite_motion.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_valid_metadata_and_duration()
	_test_non_looping_boundaries()
	_test_looping_boundaries()
	_test_intro_then_loop_boundaries()
	_test_display_delay()
	_test_invalid_data()

	if failures == 0:
		print("RMZ_SPRITE_MOTION_TEST: PASS")
		quit(0)
	else:
		push_error("RMZ_SPRITE_MOTION_TEST: %d failure(s)" % failures)
		quit(1)


func _test_valid_metadata_and_duration() -> void:
	var textures := _make_textures()
	var motion = _make_motion(textures, PackedInt32Array([0, 1, 1, 2]), false)
	_check(motion.validate(), "complete motion metadata validates")
	_check(motion.duration() == 4, "duration includes the expanded Tick track")
	_check(
		motion.resource_id == &"saber_walk"
			and motion.motion_id == 95
			and motion.source_motion == "DM095_SABER_WALK"
			and motion.source_submotion == 0
			and motion.source_set == "saber_walk_effect"
			and motion.pivot == Vector2i(50, 72)
			and motion.source_facing == RMZ_SPRITE_MOTION.SOURCE_FACING_LEFT,
		"source identity, pivot, and facing metadata are retained"
	)


func _test_non_looping_boundaries() -> void:
	var textures := _make_textures()
	var motion = _make_motion(textures, PackedInt32Array([0, 1, 1, 2]), false)
	_check(motion.frame_index_at_tick(-1) == -1, "negative tick has no frame")
	_check(motion.texture_at_tick(-1) == null, "negative tick has no texture")
	_check(not motion.is_finished_at_tick(-1), "negative tick is before playback, not finished")
	_check(motion.frame_index_at_tick(0) == 0, "non-looping playback includes its first tick")
	_check(motion.frame_index_at_tick(3) == 2, "non-looping playback includes its final tick")
	_check(motion.texture_at_tick(0) == textures[0], "texture lookup returns the tracked first texture")
	_check(motion.texture_at_tick(3) == textures[2], "texture lookup returns the tracked final texture")
	_check(not motion.is_finished_at_tick(3), "non-looping playback is active on its final tick")
	_check(motion.frame_index_at_tick(4) == -1, "non-looping playback has no frame at duration")
	_check(motion.texture_at_tick(4) == null, "non-looping playback has no texture at duration")
	_check(motion.is_finished_at_tick(4), "non-looping playback finishes at duration")
	_check(motion.is_finished_at_tick(40), "non-looping playback remains finished after duration")


func _test_looping_boundaries() -> void:
	var textures := _make_textures()
	var motion = _make_motion(textures, PackedInt32Array([0, 2, 1]), true)
	_check(motion.duration() == 3, "loop duration remains one track cycle")
	_check(motion.frame_index_at_tick(0) == 0, "loop starts at its first track entry")
	_check(motion.frame_index_at_tick(2) == 1, "loop includes its final track entry")
	_check(motion.frame_index_at_tick(3) == 0, "loop wraps exactly at duration")
	_check(motion.frame_index_at_tick(7) == 2, "loop wraps later ticks deterministically")
	_check(motion.texture_at_tick(7) == textures[2], "looped texture lookup follows the wrapped frame")
	_check(not motion.is_finished_at_tick(3), "loop does not finish at one duration")
	_check(not motion.is_finished_at_tick(300), "loop never reports a non-negative tick as finished")


func _test_intro_then_loop_boundaries() -> void:
	var textures := _make_textures()
	var motion = _make_motion(textures, PackedInt32Array([0, 1, 2, 1]), false)
	motion.loop_start_tick = 2
	_check(motion.validate(), "partial loop metadata validates")
	_check(motion.frame_index_at_tick(0) == 0, "partial loop keeps its intro")
	_check(motion.frame_index_at_tick(3) == 1, "partial loop includes its final Tick")
	_check(motion.frame_index_at_tick(4) == 2, "partial loop returns to its declared start")
	_check(motion.frame_index_at_tick(5) == 1, "partial loop advances through its suffix")
	_check(motion.frame_index_at_tick(8) == 2, "partial loop remains deterministic")
	_check(not motion.is_finished_at_tick(200), "partial loop never finishes")


func _test_display_delay() -> void:
	var textures := _make_textures()
	var motion = _make_motion(textures, PackedInt32Array([0, 1]), false)
	motion.display_delay_ticks = 2
	_check(motion.validate(), "display delay metadata validates")
	_check(motion.duration() == 4, "display delay contributes to total duration")
	_check(motion.frame_index_at_tick(0) == -1, "first delayed Tick is hidden")
	_check(motion.frame_index_at_tick(1) == -1, "last delayed Tick is hidden")
	_check(motion.frame_index_at_tick(2) == 0, "first frame starts after the display delay")
	_check(motion.frame_index_at_tick(3) == 1, "delayed motion includes its last frame")
	_check(motion.is_finished_at_tick(4), "delayed motion finishes after delay and content")


func _test_invalid_data() -> void:
	var empty_motion = RMZ_SPRITE_MOTION.new()
	_check(not empty_motion.validate(), "default empty motion is invalid")
	_check(empty_motion.duration() == 0, "empty motion has zero duration")
	_check(empty_motion.frame_index_at_tick(0) == -1, "empty motion frame lookup is safe")
	_check(empty_motion.texture_at_tick(0) == null, "empty motion texture lookup is safe")
	_check(empty_motion.is_finished_at_tick(0), "empty non-looping motion has ended at tick zero")

	var textures := _make_textures()
	var bad_track = _make_motion(textures, PackedInt32Array([0, -1, 3]), false)
	_check(not bad_track.validate(), "negative and out-of-range track references are invalid")
	_check(bad_track.frame_index_at_tick(1) == -1, "negative frame reference resolves safely")
	_check(bad_track.frame_index_at_tick(2) == -1, "out-of-range frame reference resolves safely")
	_check(bad_track.texture_at_tick(2) == null, "invalid frame reference has no texture")

	var null_frames: Array[Texture2D] = [textures[0], null]
	var null_texture_motion = _make_motion(null_frames, PackedInt32Array([1]), false)
	_check(not null_texture_motion.validate(), "null texture frame is invalid")
	_check(null_texture_motion.frame_index_at_tick(0) == 1, "valid frame index remains inspectable with null data")
	_check(null_texture_motion.texture_at_tick(0) == null, "null tracked texture resolves safely")

	var bad_metadata = _make_motion(textures, PackedInt32Array([0]), false)
	bad_metadata.motion_id = -1
	bad_metadata.resource_id = &""
	bad_metadata.source_motion = "   "
	bad_metadata.source_submotion = -1
	bad_metadata.source_set = ""
	bad_metadata.source_manifest_sha256 = "bad"
	bad_metadata.source_facing = 0
	_check(not bad_metadata.validate(), "invalid identity and facing metadata are rejected")
	var errors: PackedStringArray = bad_metadata.validation_errors()
	_check(
		errors.size() == 7
			and errors[0].contains("resource_id")
			and errors[1].contains("motion_id")
			and errors[2].contains("source_motion")
			and errors[3].contains("source_submotion")
			and errors[4].contains("source_set")
			and errors[5].contains("source_manifest_sha256")
			and errors[6].contains("source_facing"),
		"validation errors identify each invalid metadata field"
	)


func _make_motion(textures: Array[Texture2D], track: PackedInt32Array, loops: bool):
	var motion = RMZ_SPRITE_MOTION.new()
	motion.resource_id = &"saber_walk"
	motion.motion_id = 95
	motion.source_motion = "DM095_SABER_WALK"
	motion.source_submotion = 0
	motion.source_set = "saber_walk_effect"
	motion.source_manifest_sha256 = "a".repeat(64)
	motion.frames = textures
	motion.tick_track = track
	motion.pivot = Vector2i(50, 72)
	motion.source_facing = RMZ_SPRITE_MOTION.SOURCE_FACING_LEFT
	motion.loop_start_tick = 0 if loops else -1
	return motion


func _make_textures() -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	for color in [Color.RED, Color.GREEN, Color.BLUE]:
		var image := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(color)
		textures.append(ImageTexture.create_from_image(image))
	return textures


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
