extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const PRIVATE_ZERO_SPRITES := preload("res://scripts/private_zero_sprite_set.gd")

var failures := 0
var test_world: Node2D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_ensure_input_actions()
	_release_actions()
	_test_animation_tracks()
	_build_test_world()
	await _test_right_wall_slide_and_normal_jump()
	await _test_delayed_dash_wall_jump()
	await _test_left_wall_slide_and_dash_jump()
	await _test_air_dash_rejection()
	_release_actions()
	test_world.queue_free()
	await process_frame

	if failures == 0:
		print("WALL_MOTION_TEST: PASS")
		quit(0)
	else:
		push_error("WALL_MOTION_TEST: %d failure(s)" % failures)
		quit(1)


func _test_animation_tracks() -> void:
	var sprites: PrivateZeroSpriteSet = PRIVATE_ZERO_SPRITES.new()
	_check(sprites.load_frames(), "private Zero movement frames load")
	_check(sprites.exact_wall_frames_available, "DM005/DM006 exact wall frames load")
	_check(sprites.wall_saber_frames_available, "wall Saber metasprites load")

	_check_wall_track(
		sprites,
		"slide",
		[0, 1, 2, 4, 5, 7, 8, 11, 12, 17, 18, 23, 24, 29, 30, 35, 36, 41, 42],
		[0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 4, 4, 5],
		"DM005 wall enter/slide track keeps its 2/3/3/4/6 Tick boundaries and loop"
	)
	_check_wall_track(
		sprites,
		"jump",
		[0, 3, 4, 6, 7, 9, 10, 12, 13, 15, 16, 18, 19],
		[8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 9, 9, 10],
		"DM005 normal wall-jump track keeps its 4/3/3/3/3 Tick boundaries and loop"
	)
	_check_wall_track(
		sprites,
		"dash_jump",
		[0, 1, 2, 3, 4, 7, 8, 11, 12, 15, 16, 19, 20, 23, 24],
		[3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 5, 5, 6],
		"DM006 Dash wall-jump track keeps its 2/2/4/4/4/4 Tick boundaries and loop"
	)
	_check(sprites.wall_frame_index_for("jump_turn", 0) == 13 and sprites.wall_frame_index_for("jump_turn", 3) == 13 and sprites.wall_frame_index_for("jump_turn", 4) == -1, "DM005 wall-jump turn shows frame 13 for exactly four Ticks")
	_check(sprites.wall_frame_index_for("dash_jump_promoted", 0) == 4 and sprites.wall_frame_index_for("dash_jump_promoted", 3) == 4 and sprites.wall_frame_index_for("dash_jump_promoted", 4) == 5, "late Dash promotion enters DM006 at command 1 with a four-Tick hold")
	_check(sprites.wall_frame_index_for("dash_jump_turn", 0) == 9 and sprites.wall_frame_index_for("dash_jump_turn", 3) == 9 and sprites.wall_frame_index_for("dash_jump_turn", 4) == -1, "DM006 Dash wall-jump turn shows frame 9 for exactly four Ticks")

	_check_buster_track(
		sprites,
		[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 20],
		[2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7],
		"prototype wall Buster adapts the firing metasprites to its 12-Tick cooldown"
	)
	_check_saber_track(
		sprites,
		"saber_wall",
		[0, 1, 2, 3, 4, 6, 8, 10, 14, 18, 23, 99],
		[0, 0, 6, 8, 7, 11, 12, 9, 10, 5, 5, 5],
		"wall Saber follows the DM005 normal slash track"
	)
	_check_saber_track(
		sprites,
		"saber_wall_charge",
		[0, 5, 6, 8, 10, 14, 16, 18, 20, 24, 27, 99],
		[0, 0, 6, 7, 8, 11, 12, 9, 10, 5, 5, 5],
		"charged wall Saber follows the DM005 charged slash track"
	)

	var slide_pose := sprites.wall_pose_data_for("slide", 0)
	var jump_pose := sprites.wall_pose_data_for("jump", 0)
	var dash_jump_pose := sprites.wall_pose_data_for("dash_jump", 0)
	var saber_pose := sprites.saber_pose_data_for("saber_wall", 3)
	var buster_pose := sprites.buster_pose_data_for("wall", 10, 0)
	_check(slide_pose.get("animation") == "wall_base" and slide_pose.get("frame") == 0, "wall slide selects wall_base")
	_check(jump_pose.get("animation") == "wall_base" and jump_pose.get("frame") == 8, "normal wall jump selects wall_base")
	_check(dash_jump_pose.get("animation") == "wall_jump_dash" and dash_jump_pose.get("frame") == 3, "Dash wall jump selects wall_jump_dash")
	_check(saber_pose.get("animation") == "saber_wall" and saber_pose.get("frame") == 8, "wall Saber selects saber_wall")
	_check(buster_pose.get("animation") == "buster_wall" and buster_pose.get("frame") == 7, "wall Buster selects buster_wall")


func _build_test_world() -> void:
	test_world = Node2D.new()
	test_world.name = "WallMotionTestWorld"
	root.add_child(test_world)
	_add_wall(Vector2(10, 95), Vector2(20, 240))
	_add_wall(Vector2(210, 95), Vector2(20, 240))


func _test_right_wall_slide_and_normal_jump() -> void:
	Input.action_press("move_right")
	var player := _spawn_player(Vector2(191, 70), Vector2(0, 120))
	await _wait_for_wall_slide(player)

	_check(player.is_on_wall(), "right wall collision is acquired")
	_check(player.wall_visual_kind == "slide" and player.state == "wall", "pressing into the right wall enters the local slide state")
	_check(player.facing == -1 and player.private_visual_facing() == 1 and player.private_sprite_scale_x(player.private_visual_facing()) == -1.0, "right-wall body faces the wall while gameplay direction remains left/away")
	_check(player._saber_effect_visual_facing("saber_wall") == player.private_visual_facing(), "right-wall Saber effect shares the body's OAM X-flip")
	_check(is_equal_approx(player.velocity.y, FeelTuning.WALL_SLIDE_SPEED), "right-wall slide owns the original fall speed")
	_check(player._body_shape.size == Vector2(14, 30), "wall slide uses the narrow collision pose")
	_check(player._buster_motion_kind() == "wall", "Buster resolves the wall motion track while attached")
	_check(player._select_saber_visual_kind(0) == "saber_wall" and player._select_saber_visual_kind(2) == "saber_wall_charge", "Saber resolves normal and charged wall tracks while attached")

	var first_tick := player.wall_visual_tick
	await _wait_for_wall_tick_change(player, first_tick)
	_check(player.wall_visual_tick == first_tick + 1, "wall slide advances on its own one-Tick clock")
	Input.action_press("move_left")
	await _wait_for_wall_visual(player, "")
	_check(player.horizontal_input_axis < 0.0 and player.state == "fall", "newer away input exits a right-wall slide while both directions are held")
	Input.action_release("move_left")
	await _wait_for_wall_slide(player)
	_check(player.horizontal_input_axis > 0.0 and player.wall_visual_kind == "slide", "releasing away input restores the older held wall direction")

	var expected_wall_muzzle := player.global_position + player.buster_muzzle_local_position("wall", player.facing)
	player._fire_buster()
	_check(player.buster_visual_motion_kind == "wall" and player.buster_visual_tick == 0 and player.buster_visual_ticks_remaining == FeelTuning.BUSTER_WALL_VISUAL_TICKS, "wall Buster starts its adapted 12-Tick visual track")
	var wall_shot: FeelBusterShot
	for shot: Node in get_nodes_in_group("player_buster"):
		if shot is FeelBusterShot:
			wall_shot = shot as FeelBusterShot
			break
	_check(wall_shot != null and wall_shot.direction == -1 and wall_shot.launch_kind == "wall" and wall_shot.global_position.is_equal_approx(expected_wall_muzzle), "right-wall Buster begins at the gun muzzle and travels away from the wall")

	Input.action_release("move_right")
	await _wait_for_wall_visual(player, "")
	_check(player.state == "fall" and player._body_shape.size == Vector2(15, 30), "releasing the wall direction exits the wall state and restores standing collision")
	Input.action_press("move_right")
	await _wait_for_wall_slide(player)
	_check(player.wall_visual_kind == "slide" and player.wall_visual_tick <= 1, "pressing back into the wall starts a fresh slide clock")

	Input.action_press("jump")
	await _wait_for_wall_visual(player, "jump")
	Input.action_release("move_right")
	_check(player.wall_visual_kind == "jump" and player.state == "wall_jump", "ordinary wall jump enters the dedicated DM005 state")
	_check(player.wall_visual_tick <= 1, "ordinary wall jump resets its local animation clock")
	_check(player.wall_jump_direction == -1 and player.facing == 1 and player.private_visual_facing() == 1, "right-wall normal jump moves away while retaining the original wall-facing body")
	_check(is_equal_approx(player.velocity.x, -FeelTuning.WALL_JUMP_X) and player.velocity.y < 0.0, "ordinary right-wall jump launches at wall-jump speed")
	_check(player.dash_ticks == 0 and not player._dash_shape_active and not player.dash_jump_trail_active, "ordinary wall jump does not become a Dash")

	Input.action_press("move_left")
	for _tick in FeelTuning.WALL_REGRAB_LOCK_TICKS + 2:
		await physics_frame
		if player.wall_visual_kind == "jump_turn":
			break
	_check(player.wall_visual_kind == "jump_turn" and player.facing == -1, "away input after the forced phase starts the correctly oriented DM005 turn")
	await _wait_physics(4)
	_check(player.wall_visual_kind.is_empty() and player.state == "jump", "normal wall-jump turn ends after four Ticks and returns to the ordinary air pose")
	Input.action_release("jump")
	Input.action_release("move_left")

	await _dispose_player(player)


func _test_delayed_dash_wall_jump() -> void:
	Input.action_press("move_right")
	var player := _spawn_player(Vector2(191, 70), Vector2(0, 120))
	await _wait_for_wall_slide(player)

	Input.action_press("jump")
	await _wait_for_wall_visual(player, "jump")
	Input.action_press("dash")
	await _wait_for_wall_visual(player, "dash_jump_promoted")
	_check(is_equal_approx(player.velocity.x, -FeelTuning.DASH_SPEED), "Dash during the DM005 command-0 window promotes horizontal speed")
	_check(player.facing == player.wall_jump_direction and player.private_visual_facing() == -1, "late Dash promotion immediately turns the body toward the departure direction")
	_check(player.dash_jump_trail_active, "late wall-Dash promotion enables historical afterimages")
	Input.action_release("move_right")

	var saw_zero_velocity_apex := false
	for _tick in 24:
		await physics_frame
		if is_zero_approx(player.velocity.y):
			saw_zero_velocity_apex = true
			_check(player.wall_visual_kind == "dash_jump_promoted", "wall-jump rise motion survives the zero-velocity apex Tick")
			break
	_check(saw_zero_velocity_apex, "wall Dash jump reaches an exact zero-velocity apex")
	await physics_frame
	_check(player.velocity.y > 0.0 and player.wall_visual_kind.is_empty(), "wall-jump visual changes to fall only after vertical speed becomes positive")

	Input.action_release("jump")
	Input.action_release("dash")
	await _dispose_player(player)


func _test_left_wall_slide_and_dash_jump() -> void:
	Input.action_press("move_left")
	var player := _spawn_player(Vector2(29, 70), Vector2(0, 120))
	await _wait_for_wall_slide(player)

	_check(player.is_on_wall(), "left wall collision is acquired")
	_check(player.wall_visual_kind == "slide" and player.state == "wall", "pressing into the left wall enters the local slide state")
	_check(player.facing == 1 and player.private_visual_facing() == -1 and player.private_sprite_scale_x(player.private_visual_facing()) == 1.0, "left-wall body faces the wall while gameplay direction remains right/away")
	_check(player._saber_effect_visual_facing("saber_wall_charge") == player.private_visual_facing(), "left-wall charged Saber effect shares the body's OAM X-flip")
	_check(is_equal_approx(player.velocity.y, FeelTuning.WALL_SLIDE_SPEED), "left-wall slide owns the original fall speed")

	Input.action_press("dash")
	Input.action_press("jump")
	await _wait_for_wall_visual(player, "dash_jump")
	Input.action_release("dash")
	Input.action_release("move_left")
	_check(player.wall_visual_kind == "dash_jump" and player.state == "wall_dash_jump", "holding Dash during a wall jump enters the dedicated DM006 state")
	_check(player.wall_visual_tick <= 1, "Dash wall jump resets its local animation clock")
	_check(player.wall_jump_direction == 1 and player.facing == 1, "left-wall Dash jump keeps the away-facing direction")
	_check(is_equal_approx(player.velocity.x, FeelTuning.DASH_SPEED) and player.velocity.y < 0.0, "left-wall Dash jump launches at Dash horizontal speed")
	_check(player.dash_ticks == 0 and not player._dash_shape_active, "Dash wall jump is a wall-derived move, not an airborne Dash timer")
	_check(player.dash_jump_trail_active, "Dash wall jump enables the historical-pose trail")

	await _wait_physics(5)
	_check(player.afterimage_count() >= 2 and player.afterimage_contains_state("wall_dash_jump"), "Dash wall jump leaves code-driven historical wall-jump poses")
	Input.action_press("move_left")
	await _wait_for_wall_visual(player, "dash_jump_turn")
	_check(player.facing == -1 and player.private_visual_facing() == -1, "reversing a Dash wall jump starts DM006's correctly oriented turn")
	await _wait_physics(4)
	_check(player.wall_visual_kind.is_empty() and player.state == "jump", "Dash wall-jump turn ends after four Ticks and returns to the ordinary air pose")
	Input.action_release("jump")
	Input.action_release("move_left")
	await _dispose_player(player)


func _test_air_dash_rejection() -> void:
	var player := _spawn_player(Vector2(100, 60), Vector2.ZERO)
	await _wait_physics(2)
	var start_x := player.position.x
	Input.action_press("dash")
	await _wait_physics(3)
	Input.action_release("dash")
	_check(not player.is_on_floor() and not player.is_on_wall(), "air-Dash rejection case remains clear of ground and walls")
	_check(player.dash_ticks == 0 and not player._dash_shape_active, "ordinary airborne Dash input is rejected")
	_check(is_equal_approx(player.position.x, start_x) and is_zero_approx(player.velocity.x), "rejected airborne Dash adds no horizontal movement")
	_check(not player.dash_jump_trail_active and player.afterimage_count() == 0, "rejected airborne Dash creates no trail")
	await _dispose_player(player)


func _spawn_player(spawn_position: Vector2, initial_velocity: Vector2) -> FeelPlayer:
	var player: FeelPlayer = PLAYER.new()
	player.position = spawn_position
	player.velocity = initial_velocity
	test_world.add_child(player)
	return player


func _add_wall(wall_position: Vector2, wall_size: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.position = wall_position
	wall.collision_layer = 1
	wall.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	wall.add_child(collision)
	test_world.add_child(wall)


func _wait_for_wall_slide(player: FeelPlayer) -> void:
	for _tick in 8:
		await physics_frame
		if player.wall_visual_kind == "slide":
			return
	_check(false, "player acquires wall slide within eight physics Ticks")


func _wait_for_wall_visual(player: FeelPlayer, expected_kind: String) -> void:
	for _tick in 5:
		await physics_frame
		if player.wall_visual_kind == expected_kind:
			return
	_check(false, "wall visual enters %s within five physics Ticks" % expected_kind)


func _wait_for_wall_tick_change(player: FeelPlayer, previous_tick: int) -> void:
	for _tick in 4:
		await physics_frame
		if player.wall_visual_tick != previous_tick:
			return
	_check(false, "wall visual clock advances within four physics Ticks")


func _dispose_player(player: FeelPlayer) -> void:
	_release_actions()
	player.queue_free()
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.queue_free()
	await process_frame
	await physics_frame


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


func _check_wall_track(sprites: PrivateZeroSpriteSet, visual_kind: String, ticks: Array, expected_frames: Array, label: String) -> void:
	var actual_frames: Array[int] = []
	for tick: int in ticks:
		actual_frames.append(sprites.wall_frame_index_for(visual_kind, tick))
	_check(actual_frames == expected_frames, "%s (actual %s)" % [label, actual_frames])


func _check_buster_track(sprites: PrivateZeroSpriteSet, ticks: Array, expected_frames: Array, label: String) -> void:
	var actual_frames: Array[int] = []
	for tick: int in ticks:
		actual_frames.append(sprites.buster_frame_index_for("wall", tick))
	_check(actual_frames == expected_frames, "%s (actual %s)" % [label, actual_frames])


func _check_saber_track(sprites: PrivateZeroSpriteSet, visual_kind: String, ticks: Array, expected_frames: Array, label: String) -> void:
	var actual_frames: Array[int] = []
	for tick: int in ticks:
		actual_frames.append(sprites.saber_frame_index_for(visual_kind, tick))
	_check(actual_frames == expected_frames, "%s (actual %s)" % [label, actual_frames])


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
