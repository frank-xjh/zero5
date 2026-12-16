extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	for _frame in 24:
		await process_frame
	await _wait_physics(2)

	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	await _wait_physics(5)
	await _save_view("zero_saber_original_pose.png")

	while not lab.player.attack_data.is_empty():
		await physics_frame
	Input.action_press("move_right")
	await _wait_physics(6)
	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	await _wait_physics(4)
	await _save_view("zero_saber_walk_original_pose.png")
	Input.action_release("move_right")
	await physics_frame

	Input.action_press("move_right")
	Input.action_press("sub_attack")
	await physics_frame
	Input.action_release("sub_attack")
	await _wait_physics(2)
	await _save_view("zero_buster_original_pose.png")
	Input.action_release("move_right")
	quit(0)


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
