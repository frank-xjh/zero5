extends SceneTree

const LIBRARY := preload("res://scripts/rmz_zero_motion_library.gd")

var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := LIBRARY.get_catalog()
	_check(String(catalog.get("schema", "")) == "rmz3-zero-godot-library/v1", "catalog schema is recognized")
	_check(int(catalog.get("motion_count", 0)) == 63, "catalog contains all 63 Zero motions")
	_check(int(catalog.get("resource_count", 0)) == 137, "catalog contains all 137 submotion Resources")
	_check(int(catalog.get("frame_count", 0)) == 699, "catalog records all 699 OAM frames")

	var loaded_count := 0
	for motion_data: Variant in catalog.get("motions", []):
		if not motion_data is Dictionary:
			continue
		var motion_id := int(motion_data.get("motion_id", -1))
		for submotion_data: Variant in motion_data.get("submotions", []):
			if not submotion_data is Dictionary:
				continue
			var submotion := int(submotion_data.get("submotion", -1))
			var resource: RmzSpriteMotion = LIBRARY.load_motion(motion_id, submotion)
			if resource == null or not resource.validate():
				failures.append("motion %d submotion %d loads and validates" % [motion_id, submotion])
				continue
			loaded_count += 1
	_check(loaded_count == 137, "every generated Resource reloads and validates")

	var idle: RmzSpriteMotion = LIBRARY.load_motion(0, 0)
	var run: RmzSpriteMotion = LIBRARY.load_motion(2, 0)
	var triple_slash: RmzSpriteMotion = LIBRARY.load_motion(14, 0)
	var rod: RmzSpriteMotion = LIBRARY.load_motion(30, 0)
	var shield: RmzSpriteMotion = LIBRARY.load_motion(40, 0)
	var door: RmzSpriteMotion = LIBRARY.load_motion(54, 0)
	_check(idle != null and idle.pivot == Vector2i(50, 72) and idle.source_facing == -1, "idle preserves the shared pivot and source facing")
	_check(run != null and run.loop_start_tick >= 0 and run.texture_at_tick(200) != null, "run preserves its original loop")
	_check(triple_slash != null and triple_slash.loop_start_tick < 0 and triple_slash.is_finished_at_tick(triple_slash.duration()), "triple slash preserves its finite ending")
	_check(rod != null and shield != null and door != null, "Rod, Shield and door motions are reusable")

	if failures.is_empty():
		print("RMZ ZERO LIBRARY TEST PASS: %d Resources" % loaded_count)
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
