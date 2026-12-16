extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	# First-run imports can occupy the initial draw frames; wait for a stable scene.
	for _frame in 30:
		await process_frame
	var output_dir := ProjectSettings.globalize_path("res://screenshots/feel_lab")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_dir)
	if mkdir_error != OK:
		push_error("Could not create screenshot directory: %s" % error_string(mkdir_error))
		quit(1)
		return

	# Freeze only the stage's camera-follow loop. Actors can still animate while
	# each exact 240-pixel room is framed for comparison.
	lab.set_physics_process(false)
	var captures := [
		{"name": "room_1_movement.png", "camera_x": 120.0, "player": Vector2(42, 125)},
		{"name": "room_2_wall_jump.png", "camera_x": 360.0, "player": Vector2(390, 125)},
		{"name": "room_3_combat.png", "camera_x": 600.0, "player": Vector2(560, 125)},
		{"name": "room_4_boss.png", "camera_x": 840.0, "player": Vector2(790, 125)},
	]

	for capture_index in captures.size():
		var capture: Dictionary = captures[capture_index]
		if capture_index == 3:
			lab._start_boss_encounter()
			await process_frame
		lab.player.global_position = capture["player"] as Vector2
		lab.player.velocity = Vector2.ZERO
		lab.camera.position = Vector2(float(capture["camera_x"]), 80)
		await process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var output := output_dir.path_join(String(capture["name"]))
		var error := image.save_png(output)
		if error != OK:
			push_error("Could not save screenshot: %s" % error_string(error))
			quit(1)
			return
		print("CAPTURED: ", output)
		if capture_index == 0:
			# Retain the historic single-image path used by project notes.
			var legacy_output := ProjectSettings.globalize_path("res://screenshots/feel_lab.png")
			var legacy_error := image.save_png(legacy_output)
			if legacy_error != OK:
				push_error("Could not save legacy screenshot: %s" % error_string(legacy_error))
				quit(1)
				return

	# Preserve one diagnostic reference with the same F2 overlay players use.
	lab.player.global_position = Vector2(560, 125)
	lab.player.velocity = Vector2.ZERO
	lab.camera.position = Vector2(600, 80)
	lab.collision_overlay.set_enabled(true)
	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var collision_image := root.get_texture().get_image()
	var collision_output := output_dir.path_join("room_3_collision_debug.png")
	var collision_error := collision_image.save_png(collision_output)
	if collision_error != OK:
		push_error("Could not save collision screenshot: %s" % error_string(collision_error))
		quit(1)
		return
	print("CAPTURED: ", collision_output)
	quit(0)
