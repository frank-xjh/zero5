extends SceneTree

const HITBOXES := preload("res://scripts/rmz_saber_hitbox_library.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_action_coverage()
	_test_original_visual_alignment()
	_test_ground_action_timelines()
	_test_air_phases()
	_test_charge_phases()
	_test_facing_mirror()
	if failures == 0:
		print("RMZ_SABER_HITBOX_LIBRARY_TEST: PASS")
		quit(0)
	else:
		push_error("RMZ_SABER_HITBOX_LIBRARY_TEST: %d failure(s)" % failures)
		quit(1)


func _test_action_coverage() -> void:
	for action in [
		"saber_1", "saber_2", "saber_3", "saber_run_1", "saber_run_2",
		"saber_dash", "saber_air", "saber_air_hold", "saber_air_end",
		"saber_wall", "saber_charge", "saber_air_charge", "saber_wall_charge",
	]:
		_check(HITBOXES.has_action(action), "%s is represented by original collision data" % action)
	_check(not HITBOXES.has_action("unknown_saber"), "unknown actions do not acquire a fallback hitbox")


func _test_original_visual_alignment() -> void:
	# These unions match the opaque bounds of the corresponding extracted first
	# effect frame (relative to the 80,96 OAM pivot) within one source pixel.
	_check_rect(HITBOXES.bounds_for_tick("saber_1", 0, -1), Rect2(-51, -38, 72, 33), "Saber-1 opening follows its blade arc")
	_check_rect(HITBOXES.bounds_for_tick("saber_dash", 0, -1), Rect2(-48, -34, 60, 41), "Dash Saber opening follows its blade arc")
	_check_rect(HITBOXES.bounds_for_tick("saber_wall", 0, -1), Rect2(-7, -38, 52, 44), "wall Saber opening follows its blade arc")


func _test_ground_action_timelines() -> void:
	_check(HITBOXES.boxes_for_tick("saber_1", 0, -1).size() == 2, "Saber-1 begins with two overlapping RMZ3 boxes")
	_check(HITBOXES.boxes_for_tick("saber_1", 5, -1).size() == 1, "Saber-1 contracts on command 3")
	_check(HITBOXES.boxes_for_tick("saber_1", 6, -1).is_empty(), "Saber-1 recovery starts after six damaging ticks")
	_check(HITBOXES.boxes_for_tick("saber_2", 0, -1).size() == 3, "Saber-2 opening uses the full three-box sweep")
	_check(HITBOXES.boxes_for_tick("saber_2", 5, -1).size() == 1, "Saber-2 contracts before recovery")
	_check(HITBOXES.boxes_for_tick("saber_2", 6, -1).is_empty(), "Saber-2 recovery starts after six damaging ticks")
	_check(HITBOXES.boxes_for_tick("saber_3", 8, -1).size() == 5, "Saber-3 middle arc uses all five linked boxes")
	_check(HITBOXES.boxes_for_tick("saber_3", 13, -1).size() == 1, "Saber-3 ends on its narrow trailing box")
	_check(HITBOXES.boxes_for_tick("saber_3", 14, -1).is_empty(), "Saber-3 recovery starts after fourteen damaging ticks")
	_check(HITBOXES.boxes_for_tick("saber_run_1", 0, -1).size() == 2, "walking Saber starts with its linked two-box sweep")
	_check(HITBOXES.boxes_for_tick("saber_run_2", 5, -1).size() == 1, "both walking body phases share one weapon timeline")
	_check(HITBOXES.boxes_for_tick("saber_run_2", 6, -1).is_empty(), "walking Saber has six damaging ticks")
	_check(HITBOXES.boxes_for_tick("saber_dash", 9, -1).size() == 1, "Dash Saber remains damaging through command 4")
	_check(HITBOXES.boxes_for_tick("saber_dash", 10, -1).is_empty(), "Dash Saber recovery starts after ten damaging ticks")
	_check(HITBOXES.boxes_for_tick("saber_wall", 7, -1).size() == 1, "wall Saber remains damaging through command 4")
	_check(HITBOXES.boxes_for_tick("saber_wall", 8, -1).is_empty(), "wall Saber retracts without a lingering hitbox")


func _test_air_phases() -> void:
	_check(HITBOXES.boxes_for_tick("saber_air", 0, -1).is_empty(), "normal air Saber has the original first hidden Tick")
	_check(HITBOXES.boxes_for_tick("saber_air", 1, -1).is_empty(), "normal air Saber has the original second hidden Tick")
	_check(HITBOXES.boxes_for_tick("saber_air", 2, -1).size() == 3, "normal air Saber appears with its three-box opening")
	_check(HITBOXES.boxes_for_tick("saber_air", 8, -1).size() == 1, "normal air Saber reaches the held blade box")
	for tick in 12:
		var sample := HITBOXES.sample_for_tick("saber_air_hold", tick, -1)
		_check(sample["source_command"] in [4, 5, 6] and sample["boxes"].size() == 1, "held air Saber tick %d stays on the original loop box" % tick)
	_check(HITBOXES.boxes_for_tick("saber_air_end", 0, -1).is_empty(), "air Saber ending has no damaging retraction box")
	_check(HITBOXES.boxes_for_tick("saber_air_end", 7, -1).is_empty(), "air Saber ending remains harmless through its final Tick")


func _test_charge_phases() -> void:
	_check(HITBOXES.boxes_for_tick("saber_charge", 0, -1).size() == 1, "ground charge begins on the small ignition box")
	_check(HITBOXES.boxes_for_tick("saber_charge", 6, -1).size() == 3, "ground charge expands into three linked boxes")
	_check(HITBOXES.boxes_for_tick("saber_charge", 8, -1).size() == 2, "ground charge trailing arc uses two boxes")
	_check(HITBOXES.boxes_for_tick("saber_charge", 18, -1).is_empty(), "ground charge final command is recovery")
	_check(HITBOXES.boxes_for_tick("saber_air_charge", 6, -1).size() == 3, "air charge expands into three linked boxes")
	var bridge := HITBOXES.sample_for_tick("saber_air_charge", 18, -1)
	_check(bridge["source_action"] == "saber_air" and bridge["source_command"] == 4 and bridge["boxes"].size() == 1, "air charge Tick 18 bridges to the held normal-air box")
	_check(HITBOXES.boxes_for_tick("saber_air_charge", 19, -1).is_empty(), "air charge ending submotion removes damage")
	_check(HITBOXES.boxes_for_tick("saber_wall_charge", 5, -1).is_empty(), "wall charge keeps its six-Tick startup")
	_check(HITBOXES.boxes_for_tick("saber_wall_charge", 6, -1).size() == 2, "wall charge uses both linked vertical boxes")
	_check(HITBOXES.boxes_for_tick("saber_wall_charge", 18, -1).is_empty(), "wall charge final command is recovery")


func _test_facing_mirror() -> void:
	var left := HITBOXES.boxes_for_tick("saber_1", 0, -1)
	var right := HITBOXES.boxes_for_tick("saber_1", 0, 1)
	_check(left.size() == right.size(), "facing does not change the number of Saber boxes")
	for index in left.size():
		var left_box: Dictionary = left[index]
		var right_box: Dictionary = right[index]
		var left_center: Vector2 = left_box["center"]
		var right_center: Vector2 = right_box["center"]
		_check(right_center == Vector2(-left_center.x, left_center.y), "box %d mirrors around the weapon origin" % index)
		_check(right_box["size"] == left_box["size"], "box %d keeps its size when mirrored" % index)


func _check_rect(actual: Rect2, expected: Rect2, message: String) -> void:
	_check(actual.position.distance_to(expected.position) <= 0.01 and actual.size.distance_to(expected.size) <= 0.01, "%s (actual %s)" % [message, actual])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: %s" % message)
