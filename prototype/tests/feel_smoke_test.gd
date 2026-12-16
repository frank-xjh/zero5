extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_tuning_contract()
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	await process_frame
	await _wait_physics(3)

	_check(lab.player != null, "player spawned")
	_check(lab.dummy != null, "training dummy spawned")
	_check(lab.platforms.size() >= 8, "movement lab has distinct test geometry")

	var player: FeelPlayer = lab.player
	var dummy: TrainingDummy = lab.dummy
	var private_frames_present := ResourceLoader.exists("res://assets_local/zero_mmz3/frames/idle_00.png")
	_check(not private_frames_present or player.using_original_zero_sprites, "private Zero frames load when present")
	if player.using_original_zero_sprites:
		_check(player._private_zero_sprites.weapon_frames_available, "exact RMZ3 weapon metasprites load with the movement set")
		var slash_start: Dictionary = player._private_zero_sprites.saber_pose_data_for("saber_1", 0)
		var slash_active: Dictionary = player._private_zero_sprites.saber_pose_data_for("saber_1", 6)
		var slash_end: Dictionary = player._private_zero_sprites.saber_pose_data_for("saber_1", 17)
		_check(slash_start.get("frame") == 0 and slash_active.get("frame") == 4 and slash_end.get("frame") == 8, "Saber-1 follows the original 18-Tick body sequence")
		var buster_start: Dictionary = player._private_zero_sprites.buster_pose_data_for("idle", 0, 0)
		var buster_recoil: Dictionary = player._private_zero_sprites.buster_pose_data_for("idle", 2, 0)
		var buster_recover: Dictionary = player._private_zero_sprites.buster_pose_data_for("idle", 9, 0)
		_check(buster_start.get("frame") == 2 and buster_recoil.get("frame") == 3 and buster_recover.get("frame") == 1, "Buster pose keeps the 2/4/4 visual phase adaptation")
	_check(player.private_sprite_scale_x(1) == -1.0 and player.private_sprite_scale_x(-1) == 1.0, "left-facing source sprites mirror into the logical movement direction")
	player._fire_buster()
	_check(player.buster_visual_motion_kind == "idle", "grounded Buster starts with the idle firing motion")
	Input.action_press("jump")
	await _wait_physics(2)
	Input.action_release("jump")
	_check(player.buster_visual_ticks_remaining > 0 and player.buster_visual_motion_kind == "air", "an active Buster shot switches to the air motion after jumping")
	if player.using_original_zero_sprites:
		var switched_buster_pose: Dictionary = player._current_private_pose_data(int(Engine.get_physics_frames()))
		_check(switched_buster_pose.get("animation") == "buster_air", "the rendered Buster body uses the airborne RMZ3 frame set")
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.queue_free()
	await process_frame
	player.respawn()
	await _wait_physics(2)
	player._start_saber_attack(0)
	_check(player.saber_visual_kind == "saber_1", "grounded Saber starts with the first ground slash motion")
	Input.action_press("jump")
	await _wait_physics(2)
	Input.action_release("jump")
	_check(not player.attack_data.is_empty() and player.saber_visual_kind == "saber_air", "an active Saber attack switches to the air motion after jumping")
	if player.using_original_zero_sprites:
		var switched_saber_pose: Dictionary = player._current_private_pose_data(int(Engine.get_physics_frames()))
		_check(switched_saber_pose.get("animation") == "saber_air", "the rendered Saber body uses the airborne RMZ3 frame set")
	player._clear_attack()
	player.respawn()
	await _wait_physics(2)
	var start_x := player.position.x
	Input.action_press("move_right")
	await _wait_physics(60)
	Input.action_release("move_right")
	var run_distance := player.position.x - start_x
	_check(absf(run_distance - 112.5) <= 0.75, "60-tick run covers 112.5 pixels (actual %.2f)" % run_distance)
	await _check_horizontal_input_priority(player)

	player.respawn()
	await _wait_physics(2)
	var floor_y := player.position.y
	Input.action_press("jump")
	var apex_y := floor_y
	for _tick in 44:
		await physics_frame
		apex_y = minf(apex_y, player.position.y)
	Input.action_release("jump")
	_check(absf((floor_y - apex_y) - 52.5) <= 0.75, "full jump apex is 52.5 pixels")

	player.respawn()
	await _wait_physics(2)
	floor_y = player.position.y
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _wait_physics(8)
	var short_jump_offset := floor_y - player.position.y
	_check(absf(short_jump_offset) <= 0.75, "one-tick short jump returns within the short-hop window (offset %.2f)" % short_jump_offset)

	player.respawn()
	await _wait_physics(2)
	Input.action_press("jump")
	await _wait_physics(3)
	Input.action_release("jump")
	_check(not player.is_on_floor(), "ordinary jump reaches an airborne state")
	_check(player.afterimage_count() == 0, "ordinary jump does not create Dash afterimages")
	var airborne_x := player.position.x
	Input.action_press("dash")
	await _wait_physics(3)
	Input.action_release("dash")
	_check(player.dash_ticks == 0 and not player._dash_shape_active and absf(player.position.x - airborne_x) <= 0.1, "airborne dash input is rejected")

	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_right")
	Input.action_press("dash")
	Input.action_press("jump")
	await _wait_physics(6)
	var dash_jump_trail_points := player.afterimage_positions()
	Input.action_release("move_right")
	Input.action_release("dash")
	Input.action_release("jump")
	_check(not player.is_on_floor() and absf(player.velocity.x) == FeelTuning.DASH_SPEED and player.velocity.y < 0.0, "jumping out of a ground dash preserves dash-jump speed")
	_check(player.dash_ticks == 0 and player.dash_jump_trail_active, "Dash Jump keeps its trail source after the ground Dash timer ends")
	_check(player.afterimage_contains_state("jump") and dash_jump_trail_points.size() >= 2 and dash_jump_trail_points[0].distance_to(dash_jump_trail_points[-1]) > 1.0, "Dash Jump records distinct historical jump poses along its trajectory")

	player.respawn()
	await _wait_physics(2)
	start_x = player.position.x
	Input.action_press("dash")
	await _wait_physics(2)
	var dash_shape: Vector2 = player._body_shape.size
	var dash_bottom := player._collision.position.y + dash_shape.y * 0.5
	_check(dash_shape == Vector2(26, 22) and is_equal_approx(dash_bottom, 15.0), "dash collision is 26x22 with a fixed foot point")
	# SceneTree await resumes on the boundary before the actor's first update, so sample one boundary later.
	await _wait_physics(28)
	Input.action_release("dash")
	var dash_distance := player.position.x - start_x
	_check(absf(dash_distance - 101.5) <= 0.75, "held dash covers 101.5 pixels in 29 ticks (actual %.2f)" % dash_distance)
	var ground_dash_trail_points := player.afterimage_positions()
	_check(ground_dash_trail_points.size() >= 2 and ground_dash_trail_points[0].distance_to(ground_dash_trail_points[-1]) >= 7.0, "ground Dash afterimages retain distinct historical world positions")

	player.respawn()
	player.position = Vector2(120, 77)
	player.velocity = Vector2.ZERO
	await _wait_physics(3)
	_check(player.is_on_floor(), "ledge test starts on the raised platform")
	var ledge_y := player.position.y
	Input.action_press("move_left")
	Input.action_press("dash")
	var left_ledge := false
	for _tick in 12:
		await physics_frame
		if not player.is_on_floor():
			left_ledge = true
			break
	_check(left_ledge, "ground Dash leaves the raised platform")
	_check(player.dash_ticks == 0 and is_zero_approx(player.velocity.y) and absf(player.velocity.x) == FeelTuning.DASH_SPEED, "ledge exit ends ground Dash without losing horizontal magnitude")
	_check(absf(player.position.y - ledge_y) <= 0.1 and player._dash_shape_active, "ledge-exit Tick keeps the Dash pose without hovering")
	await physics_frame
	_check(absf(player.position.y - ledge_y) <= 0.1 and is_equal_approx(player.velocity.y, FeelTuning.GRAVITY / FeelTuning.PHYSICS_FPS), "first fall Tick applies gravity after a zero-vertical-speed move")
	_check(player._body_shape.size == Vector2(15, 30) and player.state == "fall", "airborne Tick restores the normal fall collision and state")
	await physics_frame
	_check(absf((player.position.y - ledge_y) - 0.25) <= 0.05 and is_equal_approx(player.velocity.y, 30.0), "second fall Tick moves downward by 0.25 pixels")
	Input.action_release("move_left")
	Input.action_release("dash")

	player.respawn()
	player.position = Vector2(174, 100)
	player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	await _wait_physics(3)
	_check(player.is_on_wall(), "wall sensor acquires the vertical test face")
	Input.action_press("jump")
	await _wait_physics(3)
	Input.action_release("jump")
	Input.action_release("move_right")
	_check(player.velocity.x < 0.0 and player.velocity.y < 0.0, "wall jump launches away/up (v %.1f,%.1f dir %d lock %d x %.1f)" % [player.velocity.x, player.velocity.y, player.wall_jump_direction, player.wall_regrab_lock_ticks, player.position.x])

	player.respawn()
	dummy.position = player.position + Vector2(25, -1)
	dummy.hp = TrainingDummy.MAX_HP
	await _wait_physics(2)
	Input.action_press("main_attack")
	await physics_frame
	Input.action_release("main_attack")
	var observed_hitstop := false
	for _tick in 12:
		await physics_frame
		if lab.hitstop_ticks > 0:
			observed_hitstop = true
			var frozen_attack_tick: int = player.attack_tick
			var frozen_dummy_flash: int = dummy.flash_ticks
			await physics_frame
			_check(player.attack_tick == frozen_attack_tick and dummy.flash_ticks == frozen_dummy_flash, "saber hitstop freezes actor and target ticks")
			break
	_check(observed_hitstop, "saber hit requests global four-tick hitstop")
	while lab.hitstop_ticks > 0:
		await physics_frame
	_check(dummy.hp < TrainingDummy.MAX_HP, "saber active frames damage target once")

	dummy.hp = TrainingDummy.MAX_HP
	dummy.position = player.position + Vector2(45, -1)
	await _wait_physics(2)
	Input.action_press("sub_attack")
	await physics_frame
	Input.action_release("sub_attack")
	await _wait_physics(16)
	_check(dummy.hp == TrainingDummy.MAX_HP - FeelTuning.BUSTER_DAMAGE, "buster projectile reaches target")

	player._clear_attack()
	player.attack_data = FeelTuning.SABER_ATTACKS[0].duplicate()
	player.attack_data["label"] = "saber-1"
	player.attack_tick = 17
	player.saber_visual_kind = "saber_1"
	player._update_attack()
	_check(player.attack_data.is_empty() and player.saber_visual_ticks_remaining == 1 and player.saber_visual_tick == 17, "last Saber pose survives one draw Tick without extending gameplay ownership")

	player._clear_attack()
	player.attack_data = FeelTuning.CHARGE_SLASH.duplicate()
	player.attack_data["label"] = "charge-1"
	player.attack_tick = 24
	player.saber_visual_kind = "saber_air_charge"
	player._update_attack()
	var final_effect_pose := player._current_saber_effect_pose_data()
	_check(
		player.attack_data.is_empty()
			and player.saber_visual_ticks_remaining == 1
			and String(final_effect_pose.get("resource_id", "")) == "saber_air_end"
			and int(final_effect_pose.get("source_tick", -1)) == 5
			and int(final_effect_pose.get("frame", -1)) == 8
			and final_effect_pose.get("texture") != null,
		"charged aerial Saber retains the final original effect frame after gameplay ownership ends"
	)

	lab.queue_free()
	await process_frame
	if failures == 0:
		print("FEEL_SMOKE_TEST: PASS")
		quit(0)
	else:
		push_error("FEEL_SMOKE_TEST: %d failure(s)" % failures)
		quit(1)


func _check_tuning_contract() -> void:
	_check(FeelTuning.PHYSICS_FPS == 60.0, "simulation is fixed at 60 ticks")
	_check(is_equal_approx(FeelTuning.jump_apex_pixels(), 52.5), "discrete full jump apex contract is 52.5 pixels")
	_check(is_equal_approx(FeelTuning.dash_distance_pixels(), 101.5), "dash contract is 29 ticks / 101.5 pixels")
	_check(FeelTuning.COYOTE_TICKS == 0 and FeelTuning.JUMP_BUFFER_TICKS == 0, "strict preset has no coyote time or jump buffer")
	_check(FeelTuning.DASH_AFTERIMAGE_SAMPLE_TICKS == 3 and FeelTuning.DASH_AFTERIMAGE_LIMIT == 3 and FeelTuning.DASH_AFTERIMAGE_LIFETIME_TICKS == 10, "Dash trail keeps three delayed historical poses")
	for attack: Dictionary in FeelTuning.SABER_ATTACKS:
		_check(int(attack["startup"]) > 0 and int(attack["active"]) > 0 and int(attack["recovery"]) > 0, "saber phase data is complete")


func _check_horizontal_input_priority(player: FeelPlayer) -> void:
	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_left")
	await _wait_physics(2)
	_check(player.horizontal_input_axis < 0.0 and player.velocity.x < 0.0 and player.facing == -1, "left input moves and faces left")
	Input.action_press("move_right")
	await _wait_physics(2)
	_check(
		Input.is_action_pressed("move_left")
			and Input.is_action_pressed("move_right")
			and player.horizontal_input_axis > 0.0
			and player.velocity.x > 0.0
			and player.facing == 1,
		"pressing right after left makes right win while both directions remain held"
	)
	await physics_frame
	_check(player.horizontal_input_axis > 0.0 and player.velocity.x > 0.0, "right priority persists after its just-pressed Tick")
	Input.action_release("move_right")
	await _wait_physics(2)
	_check(player.horizontal_input_axis < 0.0 and player.velocity.x < 0.0 and player.facing == -1, "releasing newer right input restores held left input")
	Input.action_release("move_left")
	await _wait_physics(2)

	Input.action_press("move_right")
	await _wait_physics(2)
	_check(player.horizontal_input_axis > 0.0 and player.velocity.x > 0.0 and player.facing == 1, "right input moves and faces right")
	Input.action_press("move_left")
	await _wait_physics(2)
	_check(
		Input.is_action_pressed("move_left")
			and Input.is_action_pressed("move_right")
			and player.horizontal_input_axis < 0.0
			and player.velocity.x < 0.0
			and player.facing == -1,
		"pressing left after right makes left win while both directions remain held"
	)
	await physics_frame
	_check(player.horizontal_input_axis < 0.0 and player.velocity.x < 0.0, "left priority persists after its just-pressed Tick")
	Input.action_release("move_left")
	await _wait_physics(2)
	_check(player.horizontal_input_axis > 0.0 and player.velocity.x > 0.0 and player.facing == 1, "releasing newer left input restores held right input")
	Input.action_release("move_right")
	await _wait_physics(2)
	_check(is_zero_approx(player.horizontal_input_axis) and is_zero_approx(player.velocity.x), "releasing both horizontal inputs stops movement")

	player.respawn()
	await _wait_physics(2)
	Input.action_press("move_left")
	await _wait_physics(2)
	Input.action_press("move_right")
	await _wait_physics(2)
	Input.action_press("dash")
	await _wait_physics(2)
	_check(player.dash_ticks > 0 and player.facing == 1 and player.velocity.x == FeelTuning.DASH_SPEED, "Dash starts toward the latest direction while both directions are held")
	Input.action_release("dash")
	Input.action_release("move_right")
	Input.action_release("move_left")
	await _wait_physics(2)

	player.respawn()
	player.facing = -1
	await _wait_physics(2)
	Input.action_press("move_left")
	Input.action_press("move_right")
	await _wait_physics(2)
	_check(player.horizontal_input_axis < 0.0 and player.velocity.x < 0.0, "indistinguishable same-Tick horizontal input keeps the current facing instead of stopping")
	Input.action_release("move_right")
	Input.action_release("move_left")
	await _wait_physics(2)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
