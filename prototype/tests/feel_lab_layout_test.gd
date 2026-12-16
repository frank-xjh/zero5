extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	await process_frame
	await _wait_physics(3)

	_check(lab.camera.limit_right == 960, "camera covers four 240-pixel rooms")
	_check(lab.platforms.has(Rect2(-64, 140, 302, 32)), "original first floor geometry remains intact")
	_check(lab.platforms.has(Rect2(270, 140, 498, 32)), "original long floor geometry remains intact")
	_check(lab.platforms.has(Rect2(102, 92, 52, 8)), "original ledge test coordinate remains intact")
	_check(lab.platforms.has(Rect2(182, 74, 12, 66)), "original wall sensor coordinate remains intact")
	_check(lab.platforms.has(Rect2(304, 82, 12, 58)) and lab.platforms.has(Rect2(358, 56, 12, 84)), "second room retains the two-wall ascent route")
	_check(lab.platforms.has(Rect2(648, 88, 40, 29)), "third room includes a 23-pixel-high Dash tunnel")
	_check(lab.platforms.has(Rect2(768, 140, 192, 32)), "fourth room has a continuous Boss arena floor")

	_check(lab.hazards.size() == 2 and lab.hazards[0] == Rect2(238, 140, 32, 20), "two spike beds exist and the original spike coordinate remains intact")
	var hazard_nodes := get_nodes_in_group("feel_lab_hazard")
	_check(hazard_nodes.size() == 2, "both spike beds expose damage areas")
	for hazard_index in hazard_nodes.size():
		var area := hazard_nodes[hazard_index] as Area2D
		var visual_rect: Rect2 = area.get_meta("visual_rect") as Rect2
		var damage_bounds: Rect2 = area.get_meta("damage_bounds") as Rect2
		_check(damage_bounds == Rect2(visual_rect.position + Vector2(0, -8), Vector2(visual_rect.size.x, 8)), "spike %d damage bounds cover the visible tips" % (hazard_index + 1))
		var collision_teeth := 0
		var exact_triangle := true
		for child in area.get_children():
			if child is CollisionPolygon2D:
				collision_teeth += 1
				var polygon := (child as CollisionPolygon2D).polygon
				exact_triangle = exact_triangle and polygon.size() == 3 and is_equal_approx(polygon[1].y, -8.0) and is_equal_approx(polygon[0].y, 0.0) and is_equal_approx(polygon[2].y, 0.0)
		_check(collision_teeth == floori(visual_rect.size.x / 8.0) and exact_triangle, "spike %d collision follows every visible triangular tooth" % (hazard_index + 1))

	_check(lab.patrol_enemies.size() == 2, "combat room spawns two PatrolEnemy targets")
	_check(lab.dummy.position == Vector2(704, 127), "training dummy keeps its established test coordinate")

	var hp_before_spike: int = lab.player.hp
	lab.player.global_position = Vector2(250, 125)
	lab.player.velocity = Vector2.ZERO
	await _wait_physics(3)
	_check(lab.player.hp < hp_before_spike, "touching a visible spike tip damages Zero")
	lab.player.respawn()
	await _wait_physics(2)

	lab.player.global_position = Vector2(632, 125)
	lab.player.velocity = Vector2.ZERO
	await _wait_physics(2)
	Input.action_press("move_right")
	Input.action_press("dash")
	await _wait_physics(20)
	Input.action_release("move_right")
	Input.action_release("dash")
	_check(lab.player.global_position.x > 696.0, "ground Dash clears the 23-pixel-high tunnel")
	lab.player.respawn()
	await _wait_physics(2)

	_check(lab.boss == null and not lab.boss_started, "Boss is absent before the arena trigger")
	_check(lab.doors.size() == 2 and lab.doors[0].is_open and lab.doors[1].is_blocking(), "Boss room starts with an open entrance and sealed exit")
	_check(is_instance_valid(lab.boss_hud) and not lab.boss_hud.boss_active, "original-style Boss gauge stays hidden before entry")
	_check(is_instance_valid(lab.collision_overlay) and not lab.collision_overlay.is_enabled(), "collision overlay is attached and hidden by default")
	lab._unhandled_input(_action_event(&"toggle_hitboxes"))
	_check(lab.collision_overlay.is_enabled(), "the configured F2 action enables Feel Lab collision visualization")
	var overlay_records: Array[Dictionary] = lab.collision_overlay.collect_draw_data(lab)
	var overlay_categories: Array[String] = []
	var spike_polygon_count := 0
	for record: Dictionary in overlay_records:
		var category := String(record.get("category", ""))
		if not overlay_categories.has(category):
			overlay_categories.append(category)
		if category == CollisionDebugOverlay.CATEGORY_HAZARD and String(record.get("shape_type", "")).begins_with("collision_polygon"):
			spike_polygon_count += 1
	_check(overlay_categories.has(CollisionDebugOverlay.CATEGORY_PLAYER) and overlay_categories.has(CollisionDebugOverlay.CATEGORY_WORLD) and overlay_categories.has(CollisionDebugOverlay.CATEGORY_DAMAGEABLE), "overlay includes player, terrain, and enemy/dummy categories")
	_check(spike_polygon_count == 7, "overlay exposes all seven visible spike teeth as hazard polygons")
	lab._unhandled_input(_action_event(&"toggle_hitboxes"))
	_check(not lab.collision_overlay.is_enabled(), "F2 toggles the Feel Lab collision overlay back off")

	lab.player.global_position = lab.boss_trigger.global_position
	lab.player.velocity = Vector2.ZERO
	await _wait_physics(3)
	_check(is_instance_valid(lab.boss) and lab.boss_started, "entering the fourth room spawns Scrap Behemoth")
	_check(lab.doors[0].is_blocking() and lab.doors[1].is_blocking(), "Boss entry closes behind Zero while the exit remains sealed")
	_check(lab.boss_health_current == ScrapBehemoth.MAX_HP and lab.boss_hud.boss_active, "Boss spawn activates the 32-HP original-style gauge")

	var dummy_hp_before: int = lab.hud.dummy_hp
	lab.boss.take_damage(2, lab.player.global_position, "saber-1")
	_check(lab.boss_health_current == ScrapBehemoth.MAX_HP - 2 and lab.boss_hud.boss_hp == ScrapBehemoth.MAX_HP - 2, "Boss damage updates the dedicated Boss gauge")
	_check(lab.hud.dummy_hp == dummy_hp_before, "Boss damage does not repurpose the training-dummy meter")

	Input.action_press("reset_lab")
	await _wait_physics(2)
	Input.action_release("reset_lab")
	await process_frame
	await process_frame
	_check(not lab.boss_started and not is_instance_valid(lab.boss), "manual R reset removes the active Boss encounter")
	_check(lab.doors[0].is_open and lab.doors[1].is_blocking(), "manual R reset reopens the entrance and reseals the exit")
	_check(lab.player.global_position.distance_to(lab.player.spawn_point) < 2.0, "manual R reset returns Zero to the stage spawn")
	_check(lab.boss_trigger.monitoring, "manual R reset rearms the Boss entry trigger")

	lab.player.global_position = lab.boss_trigger.global_position
	lab.player.velocity = Vector2.ZERO
	await _wait_physics(3)
	_check(is_instance_valid(lab.boss) and lab.boss_started, "the Boss trigger can start a fresh attempt after manual reset")

	if is_instance_valid(lab.boss):
		lab.boss.take_damage(ScrapBehemoth.MAX_HP, lab.player.global_position, "saber-3")
	await process_frame
	_check(lab.boss_defeated and lab.doors[0].is_open and lab.doors[1].is_open, "defeating the Boss opens both arena doors")

	lab.queue_free()
	await process_frame
	if failures == 0:
		print("FEEL_LAB_LAYOUT_TEST: PASS")
		quit(0)
	else:
		push_error("FEEL_LAB_LAYOUT_TEST: %d failure(s)" % failures)
		quit(1)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _action_event(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
