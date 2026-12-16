extends SceneTree

const FERRIC_SLICE := preload("res://scenes/ferric_slice.tscn")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var stage := FERRIC_SLICE.instantiate()
	root.add_child(stage)
	for _frame in 30:
		await process_frame
	await _wait_physics(3)
	await _save_view("ferric_room1.png")

	stage.player.global_position = Vector2(286, 125)
	stage.player.spawn_point = stage.player.global_position
	await _wait_physics(28)
	await _save_view("ferric_room2.png")

	stage.player.global_position = Vector2(522, 125)
	stage._start_boss_encounter()
	await _wait_physics(28)
	await _save_view("ferric_boss.png")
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
