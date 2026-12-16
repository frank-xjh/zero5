extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	for _frame in 24:
		await process_frame

	if not await _place_on_right_wall(lab.player):
		quit(1)
		return
	await _save_view("zero_wall_slide.png")

	lab.player.buster_cooldown_ticks = 0
	lab.player._fire_buster()
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.set_physics_process(false)
	await process_frame
	await _save_view("zero_wall_buster_muzzle.png")
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.queue_free()
	await process_frame

	lab.player.buster_cooldown_ticks = 0
	Input.action_press("sub_attack")
	await physics_frame
	Input.action_release("sub_attack")
	await _wait_physics(5)
	await _save_view("zero_wall_buster.png")
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.queue_free()
	await process_frame

	if not await _place_on_right_wall(lab.player):
		quit(1)
		return
	Input.action_press("jump")
	if not await _wait_for_wall_visual(lab.player, "jump"):
		quit(1)
		return
	Input.action_release("move_right")
	await _wait_physics(2)
	await _save_view("zero_wall_normal_jump.png")
	Input.action_release("jump")

	if not await _place_on_right_wall(lab.player):
		quit(1)
		return
	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	await _wait_physics(5)
	await _save_view("zero_wall_saber.png")

	while not lab.player.attack_data.is_empty():
		await physics_frame
	if not await _place_on_right_wall(lab.player):
		quit(1)
		return
	Input.action_press("dash")
	await physics_frame
	Input.action_press("jump")
	if not await _wait_for_wall_visual(lab.player, "dash_jump"):
		quit(1)
		return
	await _wait_physics(5)
	Input.action_release("jump")
	Input.action_release("dash")
	Input.action_release("move_right")
	await _save_view("zero_wall_dash_jump.png")
	quit(0)


func _place_on_right_wall(player: FeelPlayer) -> bool:
	_release_actions()
	player.respawn()
	player.invulnerable_ticks = 0
	player.global_position = Vector2(173, 90)
	player.velocity = Vector2(0, 120)
	Input.action_press("move_right")
	for _tick in 10:
		await physics_frame
		if player.wall_visual_kind == "slide":
			return true
	push_error("Could not acquire the feel-lab right wall")
	return false


func _wait_for_wall_visual(player: FeelPlayer, expected_kind: String) -> bool:
	for _tick in 5:
		await physics_frame
		if player.wall_visual_kind == expected_kind:
			return true
	push_error("Wall visual did not enter %s" % expected_kind)
	return false


func _save_view(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := ProjectSettings.globalize_path("res://screenshots/%s" % filename)
	var error := image.save_png(output)
	if error != OK:
		push_error("Could not save screenshot: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURED: ", output)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _release_actions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"main_attack", &"sub_attack"]:
		Input.action_release(action)
