extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	for _frame in 20:
		await process_frame
	await _wait_physics(3)

	Input.action_press("move_right")
	Input.action_press("dash")
	await _wait_physics(4)
	Input.action_press("jump")
	await _wait_physics(8)
	Input.action_release("jump")
	Input.action_release("dash")
	Input.action_release("move_right")

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := ProjectSettings.globalize_path("res://screenshots/dash_jump_trail.png")
	var error := image.save_png(output)
	if error == OK:
		print("CAPTURED: ", output)
		quit(0)
	else:
		push_error("Could not save screenshot: %s" % error_string(error))
		quit(1)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame
