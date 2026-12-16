extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")
const PRIVATE_ZERO_SPRITES := preload("res://scripts/private_zero_sprite_set.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_ensure_input_actions()
	_release_actions()
	_test_walking_saber_frames()
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	await process_frame
	await _wait_physics(3)
	var player: FeelPlayer = lab.player

	await _test_walking_slash(player)
	await _test_overlapping_direction_walking_slash(player)
	await _test_walking_slash_hit(player, lab.dummy, lab)
	await _test_walk_cancel_preserves_new_saber_press(player)
	await _test_standing_combo_lock(player)
	await _test_standing_combo_followup(player)
	await _test_standing_combo_context_cancel(player)
	await _test_walking_slash_jump_cancel(player)
	await _test_local_gait_clock(player)
	_release_actions()
	lab.queue_free()
	await process_frame

	if failures == 0:
		print("SABER_WALK_TEST: PASS")
		quit(0)
	else:
		push_error("SABER_WALK_TEST: %d failure(s)" % failures)
		quit(1)


func _test_walking_saber_frames() -> void:
	var sprites: PrivateZeroSpriteSet = PRIVATE_ZERO_SPRITES.new()
	_check(sprites.load_frames(), "private Zero frames load with walking Saber motions")
	_check(sprites.weapon_frames_available, "DM021/DM022 walking Saber metasprites load")
	_check(sprites.saber_walk_effect_frames_available, "DM095 walking Saber effect metasprites load")
	var expected_frames := [10, 5, 6, 7, 8, 9, 0, 1, 2, 3, 4]
	var actual_frames: Array[int] = []
	for gait_frame in expected_frames.size():
		actual_frames.append(sprites.saber_run_frame_index_for(gait_frame))
	_check(actual_frames == expected_frames, "walking Saber follows the original run command order")
	for gait_frame in expected_frames.size():
		var opening_pose := sprites.saber_pose_data_for("saber_run_1", 0, gait_frame)
		var recovery_pose := sprites.saber_pose_data_for("saber_run_2", 99, gait_frame)
		var run_pose := sprites.run_pose_data_for(gait_frame)
		_check(
			opening_pose.get("animation") == "saber_run_1"
				and recovery_pose.get("animation") == "saber_run_2"
				and opening_pose.get("frame") == recovery_pose.get("frame")
				and run_pose.get("frame") == opening_pose.get("frame"),
			"run to DM021 to DM022 preserves gait slot %d" % gait_frame
		)
	_check(
		sprites.run_gait_slot_for_tick(0) == 0
			and sprites.run_gait_slot_for_tick(3) == 0
			and sprites.run_gait_slot_for_tick(4) == 1
			and sprites.run_gait_slot_for_tick(43) == 10
			and sprites.run_gait_slot_for_tick(44) == 1,
		"run gait shows the four-tick intro once, then loops commands 1 through 10"
	)
	var expected_effect_frames := [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
	var actual_effect_frames: Array[int] = []
	for visual_tick in expected_effect_frames.size():
		actual_effect_frames.append(int(sprites.saber_walk_effect_pose_data_for(visual_tick).get("frame", -1)))
	_check(actual_effect_frames == expected_effect_frames, "DM095 effect follows its original 1/1/2/2/2/2/2 sequence")
	_check(sprites.saber_walk_effect_pose_data_for(12).is_empty(), "DM095 effect ends after twelve visual ticks")
	var effect_texture := sprites.saber_walk_effect_pose_data_for(0).get("texture") as Texture2D
	var effect_image := effect_texture.get_image() if effect_texture != null else null
	var opaque_pixels := 0
	var opaque_black_pixels := 0
	if effect_image != null:
		for y in effect_image.get_height():
			for x in effect_image.get_width():
				var pixel := effect_image.get_pixel(x, y)
				if pixel.a <= 0.0:
					continue
				opaque_pixels += 1
				if is_zero_approx(pixel.r) and is_zero_approx(pixel.g) and is_zero_approx(pixel.b):
					opaque_black_pixels += 1
	_check(opaque_pixels > 0 and opaque_black_pixels == 0, "DM095 removes every opaque black palette-background pixel")
	_check(
		int(FeelTuning.SABER_WALK_ATTACK["startup"]) == 0
			and int(FeelTuning.SABER_WALK_ATTACK["active"]) == 6
			and int(FeelTuning.SABER_WALK_ATTACK["recovery"]) == 10,
		"walking Saber uses the original zero/six/ten phase split"
	)


func _test_walking_slash(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	var start_x := player.position.x
	Input.action_press("move_right")
	await _wait_physics(2)
	var gait_tick_before_attack := player.run_gait_tick
	await _tap_saber(player)
	_check(player.saber_attack_family == "walk", "real direction and Saber input selects the walking family")
	_check(player.attack_data.get("label") == "saber-walk" and player.combo_index == -1, "walking Saber is one attack outside the standing combo")
	_check(player.saber_visual_kind == "saber_run_1" and player.saber_visual_tick <= 1, "walking Saber begins in the DM021 opening phase on button press")
	_check(player._attack_phase() == "active", "walking Saber hitbox is active from its first logical tick")
	_check(player.position.x > start_x and player.velocity.x > 0.0, "walking Saber keeps ordinary ground movement")
	_check(player.run_gait_active and player.run_gait_tick > gait_tick_before_attack, "entering DM021 advances instead of resetting the live run gait clock")

	await _wait_physics(2)
	_check(player.saber_visual_kind == "saber_run_2", "walking Saber changes to DM022 after two ticks")
	var live_pose := player._current_private_pose_data(int(Engine.get_physics_frames()))
	_check(
		live_pose.get("animation") == "saber_run_2"
			and live_pose.get("frame") == player._private_zero_sprites.saber_run_frame_index_for(player.run_gait_slot()),
		"walking Saber body uses the same live gait slot as ordinary running"
	)

	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	_check(not player.combo_queued and player.combo_index == -1, "walking Saber rejects standing combo follow-ups")
	var timeout_ticks := 30
	while not player.attack_data.is_empty() and timeout_ticks > 0:
		await physics_frame
		timeout_ticks -= 1
	_check(player.attack_data.is_empty() and player.saber_visual_tick == 15, "walking Saber owns exactly sixteen logical updates")
	_check(player.saber_attack_family.is_empty() and player.combo_index == -1, "walking Saber ends without leaving combo state")
	Input.action_release("move_right")


func _test_overlapping_direction_walking_slash(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_left")
	await _wait_physics(2)
	Input.action_press("move_right")
	await _wait_physics(2)
	await _tap_saber(player)
	_check(
		player.saber_attack_family == "walk"
			and player.horizontal_input_axis > 0.0
			and player.velocity.x > 0.0
			and player.facing == 1,
		"walking Saber uses the latest direction while left and right remain held"
	)
	Input.action_release("move_right")
	await _wait_physics(2)
	_check(
		player.saber_attack_family == "walk"
			and player.horizontal_input_axis < 0.0
			and player.velocity.x < 0.0
			and player.facing == -1,
		"walking Saber remains active and restores the older held direction"
	)
	Input.action_release("move_left")
	player._clear_attack()
	await _wait_physics(2)


func _test_standing_combo_lock(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	player.facing = -1
	await _tap_saber(player)
	_check(player.saber_attack_family == "combo" and player.saber_visual_kind == "saber_1", "released direction starts the standing combo")
	var locked_x := player.position.x
	Input.action_press("move_right")
	await _wait_physics(4)
	_check(absf(player.position.x - locked_x) <= 0.01 and is_zero_approx(player.velocity.x), "standing triple slash does not translate across the floor")
	_check(player.facing == -1 and is_zero_approx(player.previous_axis), "standing slash locks facing and does not consume held movement history")
	while not player.attack_data.is_empty():
		await physics_frame
	_check(is_zero_approx(player.previous_axis), "standing slash leaves a fresh run-start input boundary")
	await physics_frame
	_check(player.facing == 1 and is_equal_approx(absf(player.velocity.x), FeelTuning.RUN_START_SPEED), "held direction starts from the configured run-start speed after recovery")
	Input.action_release("move_right")


func _test_walking_slash_hit(player: FeelPlayer, dummy: TrainingDummy, lab: Node) -> void:
	_release_actions()
	player.respawn()
	var original_dummy_position := dummy.global_position
	dummy.hp = TrainingDummy.MAX_HP
	await _wait_physics(2)
	Input.action_press("move_right")
	await _wait_physics(2)
	dummy.global_position = player.global_position + Vector2(24, -1)
	await _tap_saber(player)
	_check(
		player.saber_attack_family == "walk"
			and player.saber_visual_tick == 0
			and dummy.hp == TrainingDummy.MAX_HP - int(FeelTuning.SABER_WALK_ATTACK["damage"]),
		"walking Saber deals its single hit on the first active update"
	)
	while int(lab.get("hitstop_ticks")) > 0:
		await physics_frame
	var hp_after_first_hit := dummy.hp
	while not player.attack_data.is_empty():
		await physics_frame
	_check(dummy.hp == hp_after_first_hit, "DM021 to DM022 movement does not hit the same target twice")
	dummy.global_position = original_dummy_position
	Input.action_release("move_right")


func _test_walk_cancel_preserves_new_saber_press(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_right")
	await _wait_physics(2)
	await _tap_saber(player)
	_check(player.saber_attack_family == "walk", "cancel replay test begins in the walking family")
	Input.action_release("move_right")
	Input.action_press("main_attack")
	for _tick in 3:
		await physics_frame
		# Held charge now survives locomotion changes; await the actual attack
		# transition rather than using its independent charge flag as a signal.
		if player.saber_attack_family == "combo":
			break
	_check(not player.attack_data.is_empty() and player.saber_attack_family == "combo", "same-tick direction release replays the new Saber press immediately after walk cancellation")
	Input.action_release("main_attack")
	for _tick in 3:
		await physics_frame
		if not player.attack_data.is_empty():
			break
	_check(player.saber_attack_family == "combo" and player.combo_index == 0, "releasing the replayed press keeps Saber-1 in the new stationary context")
	player._clear_attack()


func _test_standing_combo_followup(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	await _tap_saber(player)
	Input.action_press("main_attack")
	await _wait_physics(2)
	Input.action_release("main_attack")
	for _tick in 8:
		await physics_frame
		if player.combo_index == 1:
			break
	_check(player.saber_attack_family == "combo" and player.combo_index == 1 and player.saber_visual_kind == "saber_2", "ordinary grounded input still advances to Saber-2")
	player._clear_attack()


func _test_standing_combo_context_cancel(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	await _tap_saber(player)
	Input.action_press("main_attack")
	Input.action_press("jump")
	await _wait_physics(2)
	Input.action_release("main_attack")
	Input.action_release("jump")
	await physics_frame
	_check(not player.is_on_floor() and player.combo_index == 0 and not player.combo_queued, "leaving the floor clears a buffered standing follow-up")
	_check(player.saber_visual_kind == "saber_air", "the first slash may change to its existing airborne body without becoming Saber-2")

	_release_actions()
	player.respawn()
	await _wait_physics(2)
	await _tap_saber(player)
	Input.action_press("main_attack")
	Input.action_press("dash")
	await _wait_physics(2)
	Input.action_release("main_attack")
	Input.action_release("dash")
	_check(player.combo_index == 0 and not player.combo_queued and player.saber_visual_kind == "saber_dash", "starting a Dash clears a buffered standing follow-up")
	player._clear_attack()


func _test_walking_slash_jump_cancel(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_left")
	await _wait_physics(2)
	await _tap_saber(player)
	_check(player.saber_attack_family == "walk" and player.facing == -1, "leftward movement selects the mirrored walking slash")
	Input.action_press("jump")
	await _wait_physics(2)
	Input.action_release("jump")
	Input.action_release("move_left")
	_check(not player.is_on_floor() and player.attack_data.is_empty(), "jumping out of walk cancels the walking slash instead of carrying it into air")


func _test_local_gait_clock(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_right")
	await _wait_physics(8)
	var frozen_tick := player.run_gait_tick
	paused = true
	await _wait_physics(3)
	_check(player.run_gait_tick == frozen_tick, "the player-owned gait clock freezes during SceneTree hitstop")
	paused = false
	await physics_frame
	_check(player.run_gait_tick == frozen_tick + 1, "the gait clock resumes by one local tick after hitstop")
	Input.action_release("move_right")


func _tap_saber(player: FeelPlayer) -> void:
	Input.action_press("main_attack")
	for _tick in 3:
		await physics_frame
		if not player.attack_data.is_empty():
			break
	Input.action_release("main_attack")


func _release_actions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"main_attack", &"sub_attack", &"reset_lab"]:
		Input.action_release(action)


func _ensure_input_actions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"main_attack", &"sub_attack", &"reset_lab"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
