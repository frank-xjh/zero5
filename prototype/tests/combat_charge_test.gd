extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")
const COMBAT_LIBRARY := preload("res://scripts/rmz_combat_asset_library.gd")
const BUSTER_SHOT := preload("res://scripts/buster_shot.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_ensure_input_actions()
	_release_actions()
	_test_resource_library()
	await _test_projectile_profiles()
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	await process_frame
	await _wait_physics(2)
	await _test_air_saber_hold(lab.player, lab.dummy, lab)
	await _test_buster_muzzle_positions(lab.player)
	await _test_buster_charge_input(lab.player)
	await _test_charge_through_movement(lab.player)
	await _test_charge_pressed_during_recovery(lab.player)
	_test_charge_slot_poses(lab.player)
	_release_actions()
	_clear_buster_shots()
	lab.queue_free()
	await process_frame
	if failures == 0:
		print("COMBAT_CHARGE_TEST: PASS")
		quit(0)
	else:
		push_error("COMBAT_CHARGE_TEST: %d failure(s)" % failures)
		quit(1)


func _test_resource_library() -> void:
	var library: RmzCombatAssetLibrary = COMBAT_LIBRARY.new()
	_check(library.load_resources(), "manifest-pinned RMZ3 combat Resource library loads")
	_check(library.motions.size() == 9, "combat library exposes all nine projectile and charge motions")
	var normal := library.motion("buster_normal")
	var semi_spawn := library.motion("buster_semi_spawn")
	var semi_flight := library.motion("buster_semi_flight")
	var full_spawn := library.motion("buster_full_spawn")
	var full_flight := library.motion("buster_full_flight")
	_check(normal.motion_id == 133 and normal.tick_track.size() == 6 and normal.loop_start_tick == 0, "normal Buster uses looping DM133")
	_check(semi_spawn.motion_id == 134 and semi_spawn.duration() == 8 and semi_spawn.loop_start_tick == -1, "semi charge uses the eight-Tick DM134 formation")
	_check(semi_flight.motion_id == 135 and semi_flight.duration() == 16 and semi_flight.loop_start_tick == 0, "semi charge flight uses looping DM135")
	_check(full_spawn.motion_id == 136 and full_spawn.duration() == 8 and full_spawn.loop_start_tick == -1, "full charge uses the eight-Tick DM136 formation")
	_check(full_flight.motion_id == 137 and full_flight.duration() == 12 and full_flight.loop_start_tick == 0, "full charge flight uses looping DM137")
	var main_semi := library.motion("charge_main_semi")
	var sub_semi := library.motion("charge_sub_semi")
	_check(main_semi.source_submotion == 8 and main_semi.duration() == 24 and main_semi.loop_start_tick == 0, "main slot charge indicator uses SM000 submotion 8")
	_check(sub_semi.source_submotion == 18 and sub_semi.duration() == 40 and sub_semi.loop_start_tick == 16, "sub slot charge indicator uses SM000 submotion 18")
	_check(main_semi.frame_index_at_tick(0) == 23 and sub_semi.frame_index_at_tick(0) == 56, "main and sub slots begin on distinct original frames")
	var semi_texture := main_semi.texture_at_tick(0)
	var full_texture := library.motion("charge_main_full").texture_at_tick(0)
	_check(_textures_have_different_opaque_color(semi_texture, full_texture), "semi/full charge Resources retain different original palettes")
	_check(FeelTuning.SABER_CHARGE_TICKS == 40 and FeelTuning.SABER_FULL_CHARGE_TICKS == 120, "Saber charge thresholds match default RMZ3 timing")
	_check(FeelTuning.BUSTER_CHARGE_TICKS == 40 and FeelTuning.BUSTER_FULL_CHARGE_TICKS == 120, "Buster charge thresholds match default RMZ3 timing")


func _test_projectile_profiles() -> void:
	_check(BUSTER_SHOT.PROFILES[FeelBusterShot.ChargeLevel.SEMI]["formation_x_track"] == [0.0, 0.0, 4.0, 4.0, 14.0, 14.0, 22.0, 22.0], "semi charge retains the RMZ3 formation spread track")
	_check(is_equal_approx(float(BUSTER_SHOT.PROFILES[FeelBusterShot.ChargeLevel.SEMI]["formation_exit_x"]), 25.0), "semi charge enters flight at the RMZ3 muzzle-relative X offset")
	_check(BUSTER_SHOT.PROFILES[FeelBusterShot.ChargeLevel.FULL]["formation_x_track"] == [0.0, 0.0, 4.0, 4.0, 12.0, 12.0, 14.0, 14.0], "full charge retains the RMZ3 formation spread track")
	_check(is_equal_approx(float(BUSTER_SHOT.PROFILES[FeelBusterShot.ChargeLevel.FULL]["formation_exit_x"]), 18.0), "full charge enters flight at the RMZ3 muzzle-relative X offset")

	var normal := await _spawn_test_shot(FeelBusterShot.ChargeLevel.NORMAL)
	_check(normal.phase == "flight" and normal.current_motion_id() == "buster_normal", "normal Buster starts directly in flight with the original sprite")
	_check(normal.collision_size() == Vector2(8, 8) and normal.damage == 2 and is_equal_approx(normal.speed, 285.0), "normal Buster uses original collision, damage, and speed")
	_check(normal.current_pose_data().get("texture") != null, "normal Buster renders an extracted DM133 texture")
	normal.queue_free()
	await process_frame

	var semi := await _spawn_test_shot(FeelBusterShot.ChargeLevel.SEMI)
	_check(semi.phase == "forming" and semi.current_motion_id() == "buster_semi_spawn", "semi charge starts in its original formation state")
	_check(semi.collision_size() == Vector2(18, 16) and semi.damage == 6 and is_equal_approx(semi.speed, 360.0), "semi charge uses original collision, damage, and speed")
	await _wait_physics(9)
	_check(semi.phase == "flight" and semi.current_motion_id() == "buster_semi_flight" and semi.visual_tick <= 1, "semi charge changes from DM134 to DM135 after eight Ticks")
	semi.queue_free()
	await process_frame

	var full := await _spawn_test_shot(FeelBusterShot.ChargeLevel.FULL)
	_check(full.phase == "forming" and full.current_motion_id() == "buster_full_spawn", "full charge starts in its original formation state")
	_check(full.collision_size() == Vector2(24, 20) and full.damage == 12 and is_equal_approx(full.speed, 420.0), "full charge uses original collision, damage, and speed")
	await _wait_physics(9)
	_check(full.phase == "flight" and full.current_motion_id() == "buster_full_flight" and full.visual_tick <= 1, "full charge changes from DM136 to DM137 after eight Ticks")
	full.queue_free()
	await process_frame


func _spawn_test_shot(level: int) -> FeelBusterShot:
	var shot := BUSTER_SHOT.new() as FeelBusterShot
	shot.charge_level = level
	shot.position = Vector2(400, 20 + level * 24)
	root.add_child(shot)
	return shot


func _test_air_saber_hold(player: FeelPlayer, dummy: TrainingDummy, lab: Node) -> void:
	_release_actions()
	player.respawn()
	player.position = Vector2(80, 20)
	player.velocity = Vector2.ZERO
	dummy.position = Vector2(700, 20)
	dummy.hp = TrainingDummy.MAX_HP
	await physics_frame
	_check(not player.is_on_floor(), "air Saber hold test starts airborne")
	Input.action_press("main_attack")
	await _wait_physics(12)
	_check(player.air_saber_phase == "hold" and player.saber_pending, "holding Saber through the ten-Tick opener enters the persistent hold state")
	_check(player.saber_visual_kind == "saber_air_hold", "air hold selects its dedicated body/effect visual kind")
	_check(player._private_zero_sprites.saber_frame_index_for("saber_air_hold", 0) == 7, "air hold body starts at original DM025 command 7")
	var hold_effect := player._current_saber_effect_pose_data()
	_check(String(hold_effect.get("resource_id", "")) == "saber_air" and int(hold_effect.get("frame", -1)) in [4, 5, 6], "air hold keeps the looping original DM098 blade")

	var hold_boxes := player.current_saber_hitboxes_local()
	_check(hold_boxes.size() == 1, "air hold exposes the original single contact box")
	var expected_hold_damage := int(player.attack_data["damage"])
	dummy.position = player.position + (hold_boxes[0]["center"] as Vector2)
	await _wait_physics(2)
	_check(dummy.hp == TrainingDummy.MAX_HP - expected_hold_damage, "an enemy entering the held blade receives contact damage")
	var hp_after_contact := dummy.hp
	while int(lab.get("hitstop_ticks")) > 0:
		await physics_frame
	await _wait_physics(3)
	_check(dummy.hp == hp_after_contact, "one held-air attack does not damage the same target every Tick")

	Input.action_release("main_attack")
	await _wait_physics(2)
	_check(player.air_saber_phase == "end" and player.saber_visual_kind == "saber_air_end", "releasing Saber retracts through the original ending submotion")
	await _wait_physics(7)
	_check(player.attack_data.is_empty() and player.air_saber_phase.is_empty(), "air Saber end relinquishes gameplay ownership after eight Ticks")


func _test_buster_charge_input(player: FeelPlayer) -> void:
	_release_actions()
	_clear_buster_shots()
	await _wait_physics(2)
	player.buster_cooldown_ticks = 0
	Input.action_press("sub_attack")
	await _wait_physics(2)
	var shots := get_nodes_in_group("player_buster")
	_check(shots.size() == 1 and int(shots[0].get("charge_level")) == FeelBusterShot.ChargeLevel.NORMAL, "pressing Buster immediately emits one normal DM133 shot")
	player.buster_hold_ticks = FeelTuning.BUSTER_CHARGE_TICKS - 1
	await _wait_physics(2)
	_check(player.buster_pending and player.buster_hold_ticks >= FeelTuning.BUSTER_CHARGE_TICKS, "holding Buster reaches the independent sub-weapon semi-charge threshold")
	player.buster_cooldown_ticks = 0
	Input.action_release("sub_attack")
	await _wait_physics(2)
	_check(_find_buster_level(FeelBusterShot.ChargeLevel.SEMI) != null, "releasing at 40 Ticks creates the semi-charged Buster")

	_clear_buster_shots()
	await process_frame
	player.buster_cooldown_ticks = 0
	Input.action_press("sub_attack")
	await _wait_physics(2)
	player.buster_hold_ticks = FeelTuning.BUSTER_FULL_CHARGE_TICKS - 1
	await _wait_physics(2)
	player.buster_cooldown_ticks = 0
	Input.action_release("sub_attack")
	await _wait_physics(2)
	var full := _find_buster_level(FeelBusterShot.ChargeLevel.FULL)
	_check(full != null and full.phase == "forming", "releasing at 120 Ticks creates the full-charged Buster formation")
	_check(not player.buster_pending and player.buster_hold_ticks == 0, "Buster release clears only the sub-weapon charge counter")


func _test_charge_through_movement(player: FeelPlayer) -> void:
	for use_dash in [false, true]:
		_release_actions()
		_clear_buster_shots()
		player.respawn()
		player.position = Vector2(42, 125)
		player.invulnerable_ticks = 9999
		await _wait_physics(3)
		Input.action_press("move_right")
		await _wait_physics(3)
		Input.action_press("main_attack")
		Input.action_press("sub_attack")
		await _wait_physics(4)
		_check(player.saber_attack_family == "walk", "charge regression begins with a running slash")
		var before := player.saber_hold_ticks
		if use_dash:
			Input.action_press("dash")
			await _wait_physics(2)
		Input.action_press("jump")
		await _wait_physics(3)
		_check(not player.is_on_floor(), "held-charge movement test actually jumps (dash=%s)" % use_dash)
		_check(player.saber_hold_ticks > before, "run-to-jump/dash does not reset Saber charge (dash=%s)" % use_dash)
		Input.action_release("jump")
		Input.action_release("dash")
		Input.action_release("move_right")
		await _wait_physics(125)
		_check(player.is_on_floor(), "held-charge test returns to the floor")
		_check(player.saber_pending and player.saber_hold_ticks >= FeelTuning.SABER_FULL_CHARGE_TICKS, "Saber reaches full charge across movement and landing")
		_check(player.buster_pending and player.buster_hold_ticks >= FeelTuning.BUSTER_FULL_CHARGE_TICKS, "Buster reaches full charge during the same held input")
		_clear_buster_shots()
		await _wait_physics(2)
		Input.action_release("main_attack")
		Input.action_release("sub_attack")
		await _wait_physics(2)
		_check(player.attack_data.get("label", "") == "charge-2", "release after dash/jump delivers the fully charged Saber")
		_check(_find_buster_level(FeelBusterShot.ChargeLevel.FULL) != null, "release after dash/jump delivers the fully charged Buster")
		_check(not player.saber_pending and not player.buster_pending, "release consumes both held charges once")

	# An aerial opener landing used to clear the charge with its attack state.
	_release_actions()
	player.respawn()
	player.position = Vector2(42, 90)
	player.invulnerable_ticks = 9999
	await _wait_physics(2)
	Input.action_press("main_attack")
	await _wait_physics(3)
	_check(not player.air_saber_phase.is_empty(), "landing regression starts an aerial Saber attack")
	await _wait_physics(125)
	_check(player.is_on_floor() and player.saber_hold_ticks >= 120, "landing cancels the aerial animation without losing held charge")
	_release_actions()
	await _wait_physics(2)


func _test_charge_pressed_during_recovery(player: FeelPlayer) -> void:
	_release_actions()
	player.respawn()
	player.position = Vector2(42, 125)
	player.invulnerable_ticks = 9999
	await _wait_physics(3)
	Input.action_press("main_attack")
	await _wait_physics(2)
	Input.action_release("main_attack")
	await _wait_physics(2)
	_check(not player.attack_data.is_empty(), "second press occurs during the previous attack")
	Input.action_press("main_attack")
	await _wait_physics(125)
	_check(player.saber_hold_ticks >= 120, "pressing and holding during an attack still starts charge")
	_release_actions()
	await _wait_physics(2)
	_check(player.attack_data.get("label", "") == "charge-2", "recovery-time hold releases a full Saber attack")

	# Missing the initial edge while hurt must not strand a still-held button.
	player.respawn()
	player.invulnerable_ticks = 0
	player.take_damage(1, player.position + Vector2(-10, 0))
	Input.action_press("main_attack")
	Input.action_press("sub_attack")
	await _wait_physics(2)
	_check(player.hurt_ticks > 0 and player.attack_data.is_empty(), "hurt still blocks attack execution")
	await _wait_physics(150)
	_check(player.saber_hold_ticks >= 120 and player.buster_hold_ticks >= 120, "both held buttons resume charging after hurt without a re-press")
	_release_actions()
	await _wait_physics(2)


func _test_buster_muzzle_positions(player: FeelPlayer) -> void:
	var source_offsets := {
		"idle": Vector2(30, -21),
		"run": Vector2(32, -18),
		"dash": Vector2(36, -16),
		"air": Vector2(30, -22),
		"wall": Vector2(27, -18),
	}
	for motion_kind: String in source_offsets:
		var source_offset: Vector2 = source_offsets[motion_kind]
		_check(FeelTuning.BUSTER_MUZZLE_SOURCE_OFFSETS[motion_kind] == source_offset, "%s Buster retains its RMZ3 source-coordinate muzzle offset" % motion_kind)
		_check(player.buster_muzzle_local_position(motion_kind, 1) == Vector2(2 + source_offset.x, 12 + source_offset.y), "%s right-facing shot maps the RMZ3 origin to the visible muzzle" % motion_kind)
		_check(player.buster_muzzle_local_position(motion_kind, -1) == Vector2(2 - source_offset.x, 12 + source_offset.y), "%s left-facing shot mirrors around the RMZ3 actor origin" % motion_kind)

	_release_actions()
	_clear_buster_shots()
	await process_frame
	player.respawn()
	await _wait_physics(2)
	player.velocity = Vector2.ZERO
	player.facing = 1
	player.buster_cooldown_ticks = 0
	var right_muzzle := player.global_position + player.buster_muzzle_local_position("idle", 1)
	_check(player._fire_buster(FeelBusterShot.ChargeLevel.NORMAL), "right-facing idle Buster can fire for its muzzle test")
	var right_shot := _find_buster_level(FeelBusterShot.ChargeLevel.NORMAL)
	_check(right_shot != null and right_shot.launch_kind == "idle" and right_shot.global_position.is_equal_approx(right_muzzle), "right-facing normal bullet begins at the visible idle gun muzzle")

	_clear_buster_shots()
	await process_frame
	player.facing = -1
	player.buster_cooldown_ticks = 0
	var left_muzzle := player.global_position + player.buster_muzzle_local_position("idle", -1)
	_check(player._fire_buster(FeelBusterShot.ChargeLevel.SEMI), "left-facing semi Buster can fire for its formation test")
	var semi := _find_buster_level(FeelBusterShot.ChargeLevel.SEMI)
	_check(semi != null and semi.global_position.is_equal_approx(left_muzzle), "left-facing charged bullet formation begins at the visible idle gun muzzle")
	if semi != null:
		var launch_y := semi.global_position.y
		var launch_direction := semi.direction
		player.global_position += Vector2(5, -8)
		player.facing = 1
		await physics_frame
		_check(is_equal_approx(semi.global_position.y, launch_y), "non-wall charged formation preserves its launch height instead of following the body center")
		_check(semi.direction == launch_direction and semi.global_position.x < player.global_position.x, "charged formation freezes its launch direction while following only shooter X")

	_clear_buster_shots()
	await process_frame


func _test_charge_slot_poses(player: FeelPlayer) -> void:
	var main_pose := player.charge_effect_pose_data("main", FeelTuning.SABER_CHARGE_TICKS)
	var sub_pose := player.charge_effect_pose_data("sub", FeelTuning.BUSTER_CHARGE_TICKS)
	_check(String(main_pose.get("resource_id", "")) == "charge_main_semi", "Saber charge selects the original main-slot animation")
	_check(String(sub_pose.get("resource_id", "")) == "charge_sub_semi", "Buster charge selects the distinct original sub-slot animation")
	var full_pose := player.charge_effect_pose_data("sub", FeelTuning.BUSTER_FULL_CHARGE_TICKS)
	_check(String(full_pose.get("resource_id", "")) == "charge_sub_full" and int(full_pose.get("source_tick", -1)) == 80, "full charge swaps palette without restarting the sub-slot animation clock")


func _find_buster_level(level: int) -> FeelBusterShot:
	for node in get_nodes_in_group("player_buster"):
		if node is FeelBusterShot and int(node.charge_level) == level:
			return node as FeelBusterShot
	return null


func _clear_buster_shots() -> void:
	for node in get_nodes_in_group("player_buster"):
		node.queue_free()


func _textures_have_different_opaque_color(first: Texture2D, second: Texture2D) -> bool:
	if first == null or second == null:
		return false
	var first_image := first.get_image()
	var second_image := second.get_image()
	for y in first_image.get_height():
		for x in first_image.get_width():
			var first_pixel := first_image.get_pixel(x, y)
			var second_pixel := second_image.get_pixel(x, y)
			if first_pixel.a > 0.0 and second_pixel.a > 0.0 and not first_pixel.is_equal_approx(second_pixel):
				return true
	return false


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
