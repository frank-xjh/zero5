extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")

const CAPTURE_CASES := [
	{"name": "saber_1_right", "kind": "saber_1", "tick": 0, "facing": 1, "combo": 0},
	{"name": "saber_1_left", "kind": "saber_1", "tick": 0, "facing": -1, "combo": 0},
	{"name": "saber_2", "kind": "saber_2", "tick": 0, "facing": 1, "combo": 1},
	{"name": "saber_3", "kind": "saber_3", "tick": 8, "facing": 1, "combo": 2},
	{"name": "saber_walk", "kind": "saber_run_1", "tick": 6, "facing": 1, "combo": -1},
	{"name": "saber_dash", "kind": "saber_dash", "tick": 0, "facing": 1, "combo": 0},
	{"name": "saber_air", "kind": "saber_air", "tick": 2, "facing": 1, "combo": 0},
	{"name": "saber_air_hold", "kind": "saber_air_hold", "tick": 6, "facing": 1, "combo": 0},
	{"name": "saber_air_end", "kind": "saber_air_end", "tick": 0, "facing": 1, "combo": 0},
	{"name": "saber_charge", "kind": "saber_charge", "tick": 10, "facing": 1, "combo": -1},
	{"name": "saber_air_charge", "kind": "saber_air_charge", "tick": 10, "facing": 1, "combo": -1},
	{"name": "saber_air_charge_end", "kind": "saber_air_charge", "tick": 24, "facing": 1, "combo": -1},
	{"name": "saber_wall", "kind": "saber_wall", "tick": 0, "facing": -1, "combo": 0},
	{"name": "saber_wall_charge", "kind": "saber_wall_charge", "tick": 8, "facing": -1, "combo": -1},
]


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	for _frame in 24:
		await process_frame
	await _wait_physics(2)
	var player: FeelPlayer = lab.player
	player.set_physics_process(false)
	player.position = Vector2(180, 125)
	player.invulnerable_ticks = 0

	for capture_case: Dictionary in CAPTURE_CASES:
		_prepare_case(player, capture_case)
		await _save_view("%s.png" % String(capture_case["name"]))
	quit(0)


func _prepare_case(player: FeelPlayer, capture_case: Dictionary) -> void:
	var visual_kind := String(capture_case["kind"])
	player.facing = int(capture_case["facing"])
	player.combo_index = int(capture_case["combo"])
	player.saber_attack_family = "walk" if visual_kind.begins_with("saber_run") else "combo"
	player.attack_data = {
		"startup": 0,
		"active": 30,
		"recovery": 0,
		"reach": 31.0,
	}
	player.saber_visual_kind = visual_kind
	player.saber_visual_tick = int(capture_case["tick"])
	player.saber_visual_ticks_remaining = 1
	player.run_gait_tick = 24
	player.run_gait_active = visual_kind.begins_with("saber_run")
	player.wall_visual_kind = "slide" if visual_kind.begins_with("saber_wall") else ""
	player.state = _state_for_visual(visual_kind)
	player.velocity = Vector2(0.0, -80.0) if "air" in visual_kind else Vector2.ZERO
	player.queue_redraw()


func _state_for_visual(visual_kind: String) -> String:
	if visual_kind.begins_with("saber_run"):
		return "run"
	if visual_kind == "saber_dash":
		return "dash"
	if "air" in visual_kind:
		return "jump"
	if visual_kind.begins_with("saber_wall"):
		return "wall"
	return "idle"


func _save_view(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := ProjectSettings.globalize_path("res://screenshots/saber_effects/%s" % filename)
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var error := image.save_png(output)
	if error != OK:
		push_error("Could not save screenshot: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURED: ", output)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame
