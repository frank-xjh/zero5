extends SceneTree

const FERRIC_SLICE := preload("res://scenes/ferric_slice.tscn")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := FERRIC_SLICE.instantiate()
	root.add_child(stage)
	await process_frame
	await _wait_physics(5)

	_check(stage.player != null, "Ferric slice spawns the shared Zero controller")
	_check(stage.platforms.size() >= 10, "three rooms contain distinct traversal geometry")
	_check(stage.doors.size() == 3, "room gates and the exit gate are present")
	_check(stage.anchors.size() == 2 and stage.polarity_switches.size() == 3, "teaching and ascent rooms contain polarity components")
	_check(stage.room_enemies_remaining == 2, "ascent room starts with two combat targets")
	_check(stage.doors[0].is_blocking(), "first room begins gated")
	_check(stage.collision_overlay != null and not stage.collision_overlay.is_enabled(), "collision overlay is attached and hidden by default")
	stage._unhandled_input(_action_event(&"toggle_hitboxes"))
	_check(stage.collision_overlay.is_enabled(), "the configured F2 action enables collision visualization")
	var overlay_records: Array[Dictionary] = stage.collision_overlay.collect_draw_data(stage)
	_check(_has_overlay_category(overlay_records, "player") and _has_overlay_category(overlay_records, "world") and _has_overlay_category(overlay_records, "damageable"), "collision visualization includes player, terrain, and combat targets")
	stage._unhandled_input(_action_event(&"toggle_hitboxes"))
	_check(not stage.collision_overlay.is_enabled(), "the collision action toggles the overlay back off")

	stage.entrance_switch.take_damage(1, Vector2.ZERO, "buster")
	await _wait_physics(40)
	_check(stage.polarity == 1, "shooting the entrance switch changes the global field to red")
	_check(stage.entrance_anchor.is_settled(), "entrance anchor reaches its red target")
	_check(not stage.doors[0].is_blocking(), "settled teaching anchor opens the first room gate")

	var expected_spawn: Vector2 = stage.checkpoint.respawn_position()
	_check(stage.checkpoint.activate(stage.player), "main checkpoint accepts the player")
	_check(stage.player.spawn_point.is_equal_approx(expected_spawn), "checkpoint owns the next respawn position")

	stage.ascent_switch.take_damage(1, Vector2.ZERO, "saber-1")
	for enemy in stage.room_enemies:
		if is_instance_valid(enemy):
			if enemy.has_method("force_defeat"):
				enemy.call("force_defeat")
			else:
				enemy.take_damage(99, Vector2.ZERO, "saber-3")
	await _wait_physics(2)
	_check(stage.room_enemies_remaining == 0, "ascent combat gate observes both defeats")
	_check(not stage.doors[1].is_blocking(), "upper polarity switch plus enemy clear opens the boss route")

	stage._start_boss_encounter()
	await _wait_physics(2)
	_check(stage.boss_started and is_instance_valid(stage.boss), "boss bay creates Scrap Behemoth on entry")
	_check(stage.doors[1].is_blocking(), "boss entrance closes behind Zero")
	_check(stage.boss.hp == ScrapBehemoth.MAX_HP and stage.boss.armor_plates == ScrapBehemoth.MAX_ARMOR_PLATES, "miniboss starts with full health and four armor plates")
	var first_boss: Node = stage.boss
	stage.player.death_ticks = 1
	await _wait_physics(3)
	_check(not stage.boss_started and stage.boss == null and not stage.doors[1].is_blocking(), "checkpoint retry resets the boss and reopens its route")
	stage._start_boss_encounter()
	await _wait_physics(2)
	_check(is_instance_valid(stage.boss) and stage.boss != first_boss, "re-entering the bay creates a fresh miniboss attempt")
	Input.action_press("reset_lab")
	await _wait_physics(2)
	Input.action_release("reset_lab")
	await process_frame
	await process_frame
	_check(not stage.boss_started and stage.boss == null and not stage.doors[1].is_blocking(), "manual R retry also clears the Boss and reopens its route")
	_check(stage.player.global_position.distance_to(expected_spawn) < 2.0, "manual R retry returns Zero to the active checkpoint (actual %s expected %s)" % [stage.player.global_position, expected_spawn])
	stage._start_boss_encounter()
	await _wait_physics(2)
	_check(is_instance_valid(stage.boss), "the miniboss can start again after a manual R retry")

	for polarity_value in [-1, 1, -1, 1]:
		stage.boss.polarity_cooldown_remaining = 0
		_check(stage.boss.apply_polarity(polarity_value), "field pulse removes one available armor plate")
	_check(stage.boss.armor_plates == 0, "four polarity pulses fully expose the miniboss")
	stage.boss.take_damage(ScrapBehemoth.MAX_HP, stage.player.global_position, "saber-3")
	await _wait_physics(2)
	_check(stage.boss_defeated, "miniboss defeat reaches the room controller")
	_check(not stage.doors[2].is_blocking(), "miniboss defeat opens the stage exit")

	stage.queue_free()
	await process_frame
	if failures == 0:
		print("FERRIC_SLICE_TEST: PASS")
		quit(0)
	else:
		push_error("FERRIC_SLICE_TEST: %d failure(s)" % failures)
		quit(1)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _action_event(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _has_overlay_category(records: Array[Dictionary], category: String) -> bool:
	for record: Dictionary in records:
		if String(record.get("category", "")) == category:
			return true
	return false


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
