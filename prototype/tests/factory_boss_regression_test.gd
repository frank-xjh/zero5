extends SceneTree

# AI03: Z15 Hellbat two-phase regression.
# Covers cross-cycle half-HP transition, Phase-2 scatter/dash/recovery retries,
# real boss-damage death retry, full two-phase defeat, kill-frame residual damage,
# arena projectile cleanup, clear settlement and post-clear input handling.
const Factory := preload("res://scripts/runtime/factory_map.gd")
const SAVE := "user://factory_boss_regression_test.json"
const SAVE_BYTES := "{\"version\":1,\"scene\":\"res://scenes/foundry.tscn\",\"marker\":\"ai03\"}"
const SETTLE := 6

var stage: Node
var checks := 0
var failures := 0
var trace := 0
var label := ""


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok:
		return
	failures += 1
	var tick_info := str(stage.boss.tick) if is_instance_valid(stage) and is_instance_valid(stage.boss) else "-"
	var p_pos := str(stage.player.position) if is_instance_valid(stage) and is_instance_valid(stage.player) else "-"
	var b_pos := str(stage.boss.position) if is_instance_valid(stage) and is_instance_valid(stage.boss) else "-"
	push_error("AI03 %s F%s player=%s boss=%s %s" % [label, tick_info, p_pos, b_pos, detail])


func _mix(value: int) -> void:
	trace = (trace * 31 + value + 1000000007) % 1000000007


func _release_all() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down", "jump", "dash",
			"main_attack", "sub_attack", "reset_lab", "ui_accept", "pause"]:
		Input.action_release(action)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _await_scene_change(old_id: int, limit := 16) -> bool:
	for _i in limit:
		if current_scene != null and current_scene.get_instance_id() != old_id:
			await physics_frame
			return true
		await physics_frame
	return current_scene != null and current_scene.get_instance_id() != old_id


func _enter_boss_room(fresh_scene := false) -> void:
	_release_all()
	if fresh_scene or (is_instance_valid(stage) and stage.clear):
		var old_id := current_scene.get_instance_id()
		reload_current_scene()
		_check(await _await_scene_change(old_id), "scene reload timed out")
		stage = current_scene
	stage._enter(14)
	_check(stage.zone == 14 and is_instance_valid(stage.boss) and not stage.clear, "failed to enter Z15")


func _tap_action(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)


func _send_unhandled(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await physics_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _await_rebuild(old_world: Node, limit := 180) -> bool:
	for _i in limit:
		await physics_frame
		if not is_instance_valid(old_world):
			return true
	return false


func _verify_clean_boss_reset(expected_retries: int) -> void:
	for _i in SETTLE:
		await physics_frame
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	_check(stage.zone == 14 and not stage.clear, "stage did not stay active in Z15 after retry")
	_check(stage.retries == expected_retries, "expected retries=%d got %d" % [expected_retries, stage.retries])
	_check(boss.hp == 36 and boss.facing == -1 and is_equal_approx(boss.start_x, 216.0),
		"boss state not reset hp=%d facing=%d start_x=%s" % [boss.hp, boss.facing, boss.start_x])
	_check(boss.shot_tick == 0 and boss.flash == 0, "boss warning/flash not cleared")
	_check(boss._contact_shape.shape.size == Vector2(30, 56) and is_equal_approx(boss._contact_shape.position.y, -30.0),
		"boss contact collider not restored size=%s y=%s" % [boss._contact_shape.shape.size, boss._contact_shape.position.y])
	_check(player.hp == FeelTuning.MAX_HP and player.death_ticks == 0, "player HP/death not restored")
	_check(absf(player.position.x - 38.0) <= 1.0, "player did not respawn at Z15 entry x=%s" % player.position.x)
	_check(get_nodes_in_group("scrap_projectile").is_empty(), "scrap_projectile survived retry")
	_check(get_nodes_in_group("player_buster").is_empty(), "player_buster survived retry")
	_check(stage.gauges.boss_active and stage.gauges.boss_hp == 36,
		"boss gauge not reset active=%s hp=%d" % [stage.gauges.boss_active, stage.gauges.boss_hp])
	_mix(stage.retries * 17 + boss.hp + player.hp + boss.tick)


# --- 1. Cross-cycle Phase 1 -> Phase 2 replay (F1..F552) ----------------------

func _two_phase_cross_cycle() -> void:
	label = "two_phase_cycles"
	await _enter_boss_room()
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	var buster := player.action_for_weapon("buster")
	var saber := player.action_for_weapon("saber")
	var c1_shots: Array[int] = []
	var c2_shots: Array[int] = []
	var locked := {}
	var obs := {"cycle": 1}
	var player_hits: Array[int] = []
	var boss_hits: Array[Array] = []
	var half_crossed_frame := 0
	var c2_peak_y := 999.0

	stage.world.child_entered_tree.connect(func(node: Node) -> void:
		if node is ScrapProjectile:
			var cur_cycle: int = obs["cycle"]
			var t: int = boss.tick
			var bucket := c1_shots if cur_cycle == 1 else c2_shots
			bucket.append(t)
			var aim: Vector2 = locked.get(cur_cycle * 1000 + t, Vector2.ZERO)
			var angle: float = [-0.34, 0.0, 0.34][(bucket.size() - 1) % 3]
			_check(node.velocity.is_equal_approx(aim.rotated(angle) * 104.0),
				"cycle %d shot drifted off advertised ray" % cur_cycle)
	)

	for abs_f in range(1, 553):
		var cycle := 1 if abs_f <= 276 else 2
		obs["cycle"] = cycle
		var f := abs_f if cycle == 1 else abs_f - 276

		if cycle == 1:
			# Walk right to x~126, chip boss while staying > 18 at F96, dodge F94 volley
			# and F180-215 leftward dash, then cross <= 18 via saber during recovery.
			if f == 4: Input.action_press("move_right")
			if f == 52: Input.action_release("move_right")
			if f in [54, 66, 78, 140, 152, 162]: Input.action_press(buster)
			else: Input.action_release(buster)
			if f == 103:
				Input.action_press("jump")
				Input.action_press("move_right")
			if f == 130: Input.action_release("move_right")
			if f == 140: Input.action_release("jump")
			if f == 167: Input.action_press("jump")
			if f == 191: Input.action_press("move_left")
			if f == 205: Input.action_release("jump")
			if f in [226, 238, 250]: Input.action_press(saber)
			else: Input.action_release(saber)
			if f == 239: Input.action_release("move_left")
		else:
			# Cycle 2: boss starts at left (x=56, facing=+1) with hp <= 18.
			# Position Zero at the geometric mirror (x~146) facing left, dodge both
			# F94 & F114 volleys and rightward dash, then counter during F216-F257.
			Input.action_release(buster)
			if f == 1: Input.action_press("move_right")
			if f == 34: Input.action_release("move_right")
			if f == 35: Input.action_press("move_left")
			if f == 37: Input.action_release("move_left")
			if f == 103:
				Input.action_press("jump")
				Input.action_press("move_left")
			if f == 130: Input.action_release("move_left")
			if f == 140: Input.action_release("jump")
			if f == 167: Input.action_press("jump")
			if f == 191: Input.action_press("move_right")
			if f == 205: Input.action_release("jump")
			if f == 235: Input.action_press(saber)
			if f == 236: Input.action_release(saber)
			if f == 239: Input.action_release("move_right")

		var old_p := player.hp
		var old_b: int = boss.hp
		await physics_frame

		if player.hp < old_p:
			player_hits.append(abs_f)
		if boss.hp < old_b:
			boss_hits.append([abs_f, old_b, boss.hp])
			if half_crossed_frame == 0 and boss.hp <= 18:
				half_crossed_frame = abs_f

		if f == 66 or (f == 96 and boss.hp <= 18):
			var muzzle: Vector2 = boss.position + Vector2(boss.facing * 18, -30)
			locked[cycle * 1000 + (94 if f == 66 else 114)] = muzzle.direction_to(player.position)

		var expected_low := cycle == 2
		if cycle == 1 and f == 96:
			_check(boss.hp > 18, "Cycle 1 crossed half HP too early (hp=%d at F96)" % boss.hp)
		if cycle == 2 and f == 1:
			_check(boss.hp <= 18, "Cycle 2 did not start in Phase 2 (hp=%d)" % boss.hp)
		if cycle == 2 and f < 66:
			c2_peak_y = minf(c2_peak_y, boss.position.y)
		if cycle == 2 and f <= 30:
			_check(not boss.can_touch(), "Cycle 2 start-of-cycle grace missing at tick %d" % f)
		if cycle == 2 and f == 31:
			_check(boss.can_touch(), "Cycle 2 contact did not activate at tick 31")

		var pending := 94 if (f >= 66 and f < 94) else (114 if (expected_low and f >= 96 and f < 114) else 0)
		_check(boss.shot_tick == pending, "cycle %d expected shot_tick=%d got %d" % [cycle, pending, boss.shot_tick])
		_check((boss.track == 9) == (f >= 144 and f < 180), "cycle %d wrong dash warning" % cycle)
		_check((boss.track == 19) == (f >= 180 and f < 216), "cycle %d wrong dash track" % cycle)
		if f >= 180 and f < 216:
			_check(boss._contact_shape.shape.size == Vector2(30, 30), "cycle %d dash contact size wrong" % cycle)
		elif f == 216:
			_check(boss._contact_shape.shape.size == Vector2(30, 56), "cycle %d recovery contact size not restored" % cycle)
		if f >= 180:
			_check(boss.can_touch() == (f < 216 or (f >= 258 and f < 276)), "cycle %d wrong contact window" % cycle)
		# Area2D buster body_entered runs in the physics flush after VIEW; gauge catches up next tick.
		_check(stage.gauges.boss_active and (stage.gauges.boss_hp == boss.hp or stage.gauges.boss_hp == old_b),
			"boss gauge desynced gauge=%d boss=%d prev=%d" % [stage.gauges.boss_hp, boss.hp, old_b])
		_mix(abs_f + boss.tick + boss.shot_tick + boss.hp + player.hp + c1_shots.size() + c2_shots.size())

	_release_all()
	_check(half_crossed_frame > 96 and half_crossed_frame <= 276,
		"expected half-HP crossing after C1 F96 and before C2, got F%d" % half_crossed_frame)
	_check(c1_shots == [94, 94, 94], "Cycle 1 shots mismatch %s" % [c1_shots])
	_check(c2_shots == [94, 94, 94, 114, 114, 114], "Cycle 2 Phase-2 shots mismatch %s" % [c2_shots])
	_check(c2_peak_y <= 116.0, "Cycle 2 hover arc did not rise (min y=%s)" % c2_peak_y)
	_check(boss.tick == 0 and boss.facing == -1 and is_equal_approx(boss.position.x, 216.0),
		"Cycle 2 did not reset to right side tick=%d facing=%d x=%s" % [boss.tick, boss.facing, boss.position.x])
	_check(stage.gauges.boss_active and stage.gauges.boss_hp == boss.hp, "end-of-cycle gauge mismatch")
	_check(player_hits.is_empty() and player.hp == FeelTuning.MAX_HP,
		"unexpected player damage across two-phase replay: %s" % [player_hits])
	_check(boss_hits.size() >= 10 and boss.hp < 18, "expected Cycle 2 counter damage, hits=%s hp=%d" % [boss_hits, boss.hp])
	print("AI03 two_phase c1_shots=%s c2_shots=%s half_at=F%d boss_hits=%d player_hits=%s end_hp=%d" % [
		c1_shots, c2_shots, half_crossed_frame, boss_hits.size(), player_hits, boss.hp])


# --- 2. Mid-fight retries across Phase-2 scatter, dash, recovery & real death -

func _reach_phase2_cycle2() -> void:
	# Play through Cycle 1 with real weapons (same proven inputs) so boss enters
	# Cycle 2 at tick=0, facing=+1, hp <= 18 without modifying boss.hp directly.
	var player: FeelPlayer = stage.player
	var buster := player.action_for_weapon("buster")
	var saber := player.action_for_weapon("saber")
	for f in range(1, 277):
		if f == 4: Input.action_press("move_right")
		if f == 52: Input.action_release("move_right")
		if f in [54, 66, 78, 140, 152, 162]: Input.action_press(buster)
		else: Input.action_release(buster)
		if f == 103:
			Input.action_press("jump")
			Input.action_press("move_right")
		if f == 130: Input.action_release("move_right")
		if f == 140: Input.action_release("jump")
		if f == 167: Input.action_press("jump")
		if f == 191: Input.action_press("move_left")
		if f == 205: Input.action_release("jump")
		if f in [226, 238, 250]: Input.action_press(saber)
		else: Input.action_release(saber)
		if f == 239: Input.action_release("move_left")
		await physics_frame
	_release_all()
	_check(stage.boss.hp <= 18 and stage.boss.tick == 0 and stage.boss.facing == 1,
		"did not reach Cycle 2 Phase 2 hp=%d tick=%d facing=%d" % [stage.boss.hp, stage.boss.tick, stage.boss.facing])


func _mid_fight_retries() -> void:
	await _enter_boss_room()
	for _i in SETTLE:
		await physics_frame
	var nodes_before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans_before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)

	# 2a. Retry during Cycle-2 Phase-2 scatter with airborne enemy & player shots.
	label = "retry_p2_scatter"
	await _enter_boss_room()
	var retries_before: int = stage.retries
	var old_world: Node = stage.world
	await _reach_phase2_cycle2()
	var buster: String = stage.player.action_for_weapon("buster")
	while stage.boss.tick < 116:
		if stage.boss.tick == 1: Input.action_press("move_right")
		if stage.boss.tick == 34: Input.action_release("move_right")
		if stage.boss.tick == 35: Input.action_press("move_left")
		if stage.boss.tick == 37: Input.action_release("move_left")
		if stage.boss.tick == 114: Input.action_press(buster)
		else: Input.action_release(buster)
		await physics_frame
	_release_all()
	var enemy_shots := get_nodes_in_group("scrap_projectile").size()
	var player_shots := get_nodes_in_group("player_buster").size()
	_check(enemy_shots >= 3 and player_shots >= 1,
		"expected airborne Phase-2 shots before retry (enemy=%d player=%d)" % [enemy_shots, player_shots])
	await _tap_action("reset_lab")
	_check(await _await_rebuild(old_world), "retry_p2_scatter did not rebuild")
	await _verify_clean_boss_reset(retries_before + 1)
	print("AI03 retry_p2_scatter airborne_enemy=%d airborne_player=%d retries=%d" % [enemy_shots, player_shots, stage.retries])

	# 2b. Retry during Cycle-2 Phase-2 active rightward dash (30x30 contact box).
	label = "retry_p2_dash"
	await _enter_boss_room()
	retries_before = stage.retries
	old_world = stage.world
	await _reach_phase2_cycle2()
	while stage.boss.tick < 195:
		if stage.boss.tick == 1: Input.action_press("move_right")
		if stage.boss.tick == 34: Input.action_release("move_right")
		if stage.boss.tick == 103: Input.action_press("jump")
		if stage.boss.tick == 135: Input.action_release("jump")
		await physics_frame
	_release_all()
	_check(stage.boss.track == 19 and stage.boss._contact_shape.shape.size == Vector2(30, 30)
		and stage.boss.position.x > 70.0 and stage.boss.position.x < 200.0,
		"not mid-dash before retry track=%d x=%s" % [stage.boss.track, stage.boss.position.x])
	await _tap_action("reset_lab")
	_check(await _await_rebuild(old_world), "retry_p2_dash did not rebuild")
	await _verify_clean_boss_reset(retries_before + 1)
	print("AI03 retry_p2_dash retries=%d" % stage.retries)

	# 2c. Retry during Cycle-1 recovery after crossing half HP (facing=+1, start_x=56).
	label = "retry_p2_recovery"
	await _enter_boss_room()
	retries_before = stage.retries
	old_world = stage.world
	var player: FeelPlayer = stage.player
	var buster_c := player.action_for_weapon("buster")
	var saber_c := player.action_for_weapon("saber")
	for f in range(1, 255):
		if f == 4: Input.action_press("move_right")
		if f == 52: Input.action_release("move_right")
		if f in [54, 66, 78, 140, 152, 162]: Input.action_press(buster_c)
		else: Input.action_release(buster_c)
		if f == 103:
			Input.action_press("jump")
			Input.action_press("move_right")
		if f == 130: Input.action_release("move_right")
		if f == 140: Input.action_release("jump")
		if f == 167: Input.action_press("jump")
		if f == 191: Input.action_press("move_left")
		if f == 205: Input.action_release("jump")
		if f in [226, 238, 250]: Input.action_press(saber_c)
		else: Input.action_release(saber_c)
		if f == 239: Input.action_release("move_left")
		await physics_frame
	_release_all()
	_check(stage.boss.hp <= 18 and stage.boss.recovering() and stage.boss.facing == 1 and is_equal_approx(stage.boss.start_x, 56.0),
		"not in Phase-2 recovery before retry hp=%d facing=%d start_x=%s" % [stage.boss.hp, stage.boss.facing, stage.boss.start_x])
	await _tap_action("reset_lab")
	_check(await _await_rebuild(old_world), "retry_p2_recovery did not rebuild")
	await _verify_clean_boss_reset(retries_before + 1)
	print("AI03 retry_p2_recovery retries=%d" % stage.retries)

	# 2d. Real boss-damage death in Phase 2 -> 45-tick death sequence -> automatic retry.
	label = "retry_real_boss_death"
	await _enter_boss_room()
	retries_before = stage.retries
	old_world = stage.world
	await _reach_phase2_cycle2()
	var hurt_log: Array[Array] = []
	var died_at := 0
	for step in range(1, 900):
		var dx: float = stage.boss.position.x - stage.player.position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if dx > 4.0: Input.action_press("move_right")
		elif dx < -4.0: Input.action_press("move_left")
		var old_hp: int = stage.player.hp
		await physics_frame
		if stage.player.hp < old_hp:
			hurt_log.append([step, old_hp, stage.player.hp])
		if stage.player.death_ticks > 0:
			died_at = step
			break
	_release_all()
	_check(died_at > 0 and stage.player.hp == 0 and stage.player.death_ticks == 45,
		"player did not die from real Phase-2 boss attacks hurt_log=%s" % [hurt_log])
	_check(hurt_log.size() >= 6, "expected multiple real boss hits, got %s" % [hurt_log])
	_check(await _await_rebuild(old_world, 80), "real boss death did not rebuild after 45 ticks")
	await _verify_clean_boss_reset(retries_before + 1)
	print("AI03 retry_real_boss_death died_at=%d hits=%s retries=%d" % [died_at, hurt_log, stage.retries])

	# Verify zero node/orphan leaks across all retries.
	await _enter_boss_room()
	for _i in SETTLE:
		await physics_frame
	var node_growth := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes_before
	var orphan_growth := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans_before
	_check(node_growth == 0 and orphan_growth == 0,
		"boss retries leaked %d nodes and %d orphans" % [node_growth, orphan_growth])


# --- 3. Defeat, residual damage prevention & settlement -----------------------

func _assert_post_clear_stable(expected_hp: int, expected_retries: int) -> void:
	_check(stage.clear, "stage did not enter clear state")
	_check(stage.boss.hp == 0 and not stage.boss.can_touch() and stage.boss.shot_tick == 0,
		"dead boss retained active state hp=%d touch=%s shot_tick=%d" % [
			stage.boss.hp, stage.boss.can_touch(), stage.boss.shot_tick])
	_check(stage.player.hp == expected_hp and stage.player.death_ticks == 0,
		"player took residual damage on/before clear hp=%d expected=%d death=%d" % [
			stage.player.hp, expected_hp, stage.player.death_ticks])
	_check(stage.retries == expected_retries,
		"clear triggered unexpected retry (%d != %d)" % [stage.retries, expected_retries])
	_check(get_nodes_in_group("scrap_projectile").is_empty(),
		"scrap_projectile remained active after clear (%d)" % get_nodes_in_group("scrap_projectile").size())
	_check(get_nodes_in_group("player_buster").is_empty(),
		"player_buster remained active after clear (%d)" % get_nodes_in_group("player_buster").size())
	_check(not stage.gauges.boss_active, "boss gauge stayed visible after clear")
	_check(not stage.music.playing, "boss music kept playing after clear")
	var frozen_elapsed: int = stage.elapsed
	var frozen_pos: Vector2 = stage.player.position
	var buster: String = stage.player.action_for_weapon("buster")
	var leaked_dmg := false
	var moved_post_clear := false
	for i in 60:
		if i == 10:
			Input.action_press("move_right")
			Input.action_press(buster)
		elif i == 16:
			Input.action_release(buster)
			Input.action_release("move_right")
		await physics_frame
		if stage.elapsed != frozen_elapsed:
			_check(false, "elapsed kept ticking after clear (%d -> %d)" % [frozen_elapsed, stage.elapsed])
			break
		if stage.player.hp != expected_hp or stage.player.death_ticks != 0:
			leaked_dmg = true
			_check(false, "post-clear residual damage hp=%d expected=%d" % [stage.player.hp, expected_hp])
			break
		if not stage.player.position.is_equal_approx(frozen_pos):
			moved_post_clear = true
	_release_all()
	var body_shape: Variant = stage.boss.get("_body_shape")
	_check(body_shape is CollisionShape2D and body_shape.disabled and stage.boss._contact_shape.disabled,
		"dead boss colliders were not disabled")
	_check(not leaked_dmg and not moved_post_clear and stage.elapsed == frozen_elapsed,
		"post-clear state drifted over 60 ticks")
	_check(get_nodes_in_group("scrap_projectile").is_empty(), "scrap_projectile still active 60 ticks post-clear")
	_check(get_nodes_in_group("player_buster").is_empty(), "player_buster still active 60 ticks post-clear")
	_mix(int(stage.clear) * 13 + stage.player.hp + stage.retries + stage.boss.hp)


func _defeat_full_two_phase() -> void:
	label = "defeat_full_two_phase"
	await _enter_boss_room(true)
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	var buster := player.action_for_weapon("buster")
	var saber := player.action_for_weapon("saber")
	var shot_ticks: Array[int] = []
	var obs := {"saw_p2": false}
	var boss_hits: Array[Array] = []
	var player_hits: Array[int] = []
	var saw_dash := false
	var kill_frame := 0
	var hp_at_kill := 0

	stage.world.child_entered_tree.connect(func(node: Node) -> void:
		if node is ScrapProjectile:
			shot_ticks.append(boss.tick)
			if boss.tick == 114:
				obs["saw_p2"] = true
	)

	# Full 36 -> 0 HP real-input fight: cross half HP in Cycle 1, observe Cycle 2
	# Phase-2 double volley (F94 & F114) and rightward dash, then defeat boss cleanly.
	for abs_f in range(1, 560):
		var cycle := 1 if abs_f <= 276 else 2
		var f := abs_f if cycle == 1 else abs_f - 276
		if cycle == 1:
			if f == 4: Input.action_press("move_right")
			if f == 52: Input.action_release("move_right")
			if f in [54, 66, 78, 140, 152, 162]: Input.action_press(buster)
			else: Input.action_release(buster)
			if f == 103:
				Input.action_press("jump")
				Input.action_press("move_right")
			if f == 130: Input.action_release("move_right")
			if f == 140: Input.action_release("jump")
			if f == 167: Input.action_press("jump")
			if f == 191: Input.action_press("move_left")
			if f == 205: Input.action_release("jump")
			if f in [226, 238, 250]: Input.action_press(saber)
			else: Input.action_release(saber)
			if f == 239: Input.action_release("move_left")
		else:
			if f == 1: Input.action_press("move_right")
			if f == 34: Input.action_release("move_right")
			if f == 35: Input.action_press("move_left")
			if f == 37: Input.action_release("move_left")
			if f == 103:
				Input.action_press("jump")
				Input.action_press("move_left")
			if f == 130: Input.action_release("move_left")
			if f == 140: Input.action_release("jump")
			# Finish boss with rapid buster shots after Phase-2 F114 volley has fired.
			if f >= 120 and f % 10 == 0: Input.action_press(buster)
			else: Input.action_release(buster)
			if f == 167: Input.action_press("jump")
			if f == 191: Input.action_press("move_right")
			if f == 205: Input.action_release("jump")
			if f >= 225 and (f - 225) % 10 == 0: Input.action_press(saber)
			else: Input.action_release(saber)
			if f == 239: Input.action_release("move_right")

		var old_p := player.hp
		var old_b: int = boss.hp
		await physics_frame
		if boss.track == 19:
			saw_dash = true
		if player.hp < old_p:
			player_hits.append(abs_f)
		if boss.hp < old_b:
			boss_hits.append([abs_f, old_b, boss.hp])
			if boss.hp == 0 and kill_frame == 0:
				kill_frame = abs_f
				hp_at_kill = player.hp
		if stage.clear:
			break

	_release_all()
	_check(kill_frame > 0 and obs["saw_p2"] and saw_dash,
		"full two-phase defeat missing phases kill=F%d p2=%s dash=%s" % [kill_frame, obs["saw_p2"], saw_dash])
	await _assert_post_clear_stable(hp_at_kill, 0)
	print("AI03 defeat_full_two_phase kill=F%d shots=%s boss_hits=%d player_hits=%s hp=%d" % [
		kill_frame, shot_ticks, boss_hits.size(), player_hits, hp_at_kill])


func _defeat_under_volley_saber() -> void:
	# Lethal walking-saber hit (startup=0, PLAYER phase -200) on the exact frame
	# a live Phase-2 ScrapProjectile reaches Zero's hurtbox (PROJECTILE/CONTACT).
	# Zero has 2 HP: any residual projectile damage kills Zero and aborts clear!
	label = "defeat_under_volley_saber"
	await _enter_boss_room(true)
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	var retries_before: int = stage.retries
	var saber := player.action_for_weapon("saber")
	boss.hp = 2
	# Walk to x~184 (within walking saber reach of boss at x=216, outside boss contact box).
	for _i in 95:
		var dx: float = 184.0 - player.position.x
		Input.action_release("move_left")
		Input.action_release("move_right")
		if dx > 2.0: Input.action_press("move_right")
		elif dx < -2.0: Input.action_press("move_left")
		if boss.tick == 93:
			player.hp = 2
			player.invulnerable_ticks = 0
		await physics_frame
		if boss.tick == 94:
			break
	_release_all()
	_check(get_nodes_in_group("scrap_projectile").size() == 3 and boss.hp == 2 and player.hp == 2,
		"setup failed live=%d boss_hp=%d p_hp=%d" % [get_nodes_in_group("scrap_projectile").size(), boss.hp, player.hp])

	# Step until the oncoming projectile will overlap player hurtbox in 2 ticks,
	# then press walking saber (active hitbox fires next tick in PLAYER -200)
	# so boss dies on the exact frame the projectile arrives at Zero's hurtbox.
	var killed := false
	var kill_tick := 0
	for _step in 25:
		var near := false
		for shot in get_nodes_in_group("scrap_projectile"):
			var arrive_pos: Vector2 = shot.global_position + shot.velocity * (2.0 / 60.0)
			if absf(arrive_pos.x - player.global_position.x) <= 8.5 and absf(arrive_pos.y - player.global_position.y) <= 18.0:
				near = true
				break
		if near:
			Input.action_press("move_right")
			Input.action_press(saber)
			await physics_frame
			_check(boss.hp == 2, "saber killed boss 1 tick early before arrival frame")
			Input.action_release(saber)
			Input.action_release("move_right")
			await physics_frame
			killed = boss.hp == 0
			kill_tick = boss.tick
			break
		await physics_frame

	_check(killed, "walking saber did not kill boss on projectile arrival frame (boss_hp=%d)" % boss.hp)
	_check(player.hp == 2 and player.death_ticks == 0,
		"same-frame residual projectile hit player hp=%d death=%d" % [player.hp, player.death_ticks])
	await physics_frame
	await _assert_post_clear_stable(2, retries_before)
	print("AI03 defeat_under_volley_saber kill_tick=F%d hp=%d clear=%s retries=%d" % [
		kill_tick, player.hp, stage.clear, stage.retries])


func _defeat_under_volley_buster() -> void:
	# Lethal buster hit while Phase-2 ScrapProjectiles and a second player buster
	# shot are both airborne: clear must remove both enemy and player projectiles.
	label = "defeat_under_volley_buster"
	await _enter_boss_room(true)
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	var retries_before: int = stage.retries
	var buster := player.action_for_weapon("buster")
	boss.hp = 2
	for _i in 94:
		if boss.tick == 4: Input.action_press("move_right")
		if boss.tick == 48: Input.action_release("move_right")
		await physics_frame
	_release_all()
	var enemies: Array[WeakRef] = []
	for shot in get_nodes_in_group("scrap_projectile"):
		enemies.append(weakref(shot))
	_check(enemies.size() == 3, "expected 3 airborne scrap shots")
	var shots: Array[WeakRef] = []
	stage.world.child_entered_tree.connect(func(node: Node) -> void:
		if node is FeelBusterShot:
			shots.append(weakref(node))
	)
	var killed := false
	var second_in_flight := false
	var kill_tick := 0
	for f in 45:
		if f in [0, 10]: Input.action_press(buster)
		else: Input.action_release(buster)
		await physics_frame
		if boss.hp == 0 and not killed:
			killed = true
			kill_tick = boss.tick
			if shots.size() == 2:
				var second: FeelBusterShot = shots[1].get_ref()
				second_in_flight = is_instance_valid(second) and not second.is_queued_for_deletion() \
					and second.is_in_group("player_buster") and second.can_process() and second.visible
		if stage.clear:
			break
	_release_all()
	_check(killed and stage.clear, "buster kill did not clear stage")
	_check(second_in_flight, "second buster missing at defeat; launched=%d" % shots.size())
	await _assert_post_clear_stable(FeelTuning.MAX_HP, retries_before)
	for ref in enemies + shots:
		_check(ref.get_ref() == null, "defeated boss scene retained a projectile node")
	_mix(kill_tick + shots.size())
	print("AI03 defeat_under_volley_buster kill=F%d launched=%d second_in_flight=%s hp=%d clear=%s" % [
		kill_tick, shots.size(), second_in_flight, player.hp, stage.clear])


# Simulate two rooms in one SceneTree. Group membership is global, even if the
# projectiles are in different rooms or nested under a projectile container.
func _projectile_isolation() -> void:
	label = "projectile_isolation"
	await _enter_boss_room(true)
	var other := Node2D.new()
	stage.add_child(other)
	var local := Node2D.new()
	stage.world.add_child(local)
	var enemy := ScrapProjectile.new()
	var buster := FeelBusterShot.new()
	var foreign_enemy := ScrapProjectile.new()
	var foreign_buster := FeelBusterShot.new()
	for shot in [enemy, buster, foreign_enemy, foreign_buster]:
		shot.position = Vector2(-2000, -2000)
	local.add_child(enemy)
	local.add_child(buster)
	other.add_child(foreign_enemy)
	other.add_child(foreign_buster)
	var standalone := preload("res://scripts/factory_hellbat.gd").new()
	standalone.take_damage(36, Vector2.ZERO, "buster")
	_check(standalone.hp == 0 and not enemy.is_queued_for_deletion(), "detached boss changed an active room")
	standalone.free()
	var enemy_ref: WeakRef = weakref(enemy)
	var buster_ref: WeakRef = weakref(buster)
	stage.boss.take_damage(36, stage.player.position, "saber")
	_check(enemy.is_queued_for_deletion() and not enemy.is_in_group("scrap_projectile"),
		"nested room projectile not retired on the lethal frame")
	_check(not foreign_enemy.is_queued_for_deletion(), "boss cleared an unrelated room")
	for _i in 3:
		await physics_frame
	_check(stage.clear and enemy_ref.get_ref() == null and buster_ref.get_ref() == null,
		"room shots were hidden but not freed")
	_check(is_instance_valid(foreign_enemy) and foreign_enemy.visible and foreign_enemy.can_process()
		and foreign_enemy.is_in_group("scrap_projectile"), "unrelated enemy shot lost after clear")
	_check(is_instance_valid(foreign_buster) and foreign_buster.visible and foreign_buster.can_process()
		and foreign_buster.is_in_group("player_buster"), "unrelated player shot lost after clear")
	_mix(other.get_child_count())
	print("AI03 projectile_isolation survivors=%d" % other.get_child_count())
	other.free()


func _defeat_mid_dash() -> void:
	# Kill boss with walking saber during active dash (F180-F215) with zero
	# player i-frames while boss contact box actually overlaps Zero's hurtbox.
	label = "defeat_mid_dash"
	await _enter_boss_room(true)
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	var retries_before: int = stage.retries
	var saber := player.action_for_weapon("saber")
	boss.hp = 2
	for f in range(1, 181):
		if f == 4: Input.action_press("move_right")
		if f == 52: Input.action_release("move_right")
		if f == 103:
			Input.action_press("jump")
			Input.action_press("move_right")
		if f == 130: Input.action_release("move_right")
		if f == 140: Input.action_release("jump")
		await physics_frame
	_release_all()
	_check(boss.track == 19 and boss.can_touch(), "boss not actively dashing")
	_check(player.hp == FeelTuning.MAX_HP and player.invulnerable_ticks == 0,
		"player not clean before mid-dash kill hp=%d invuln=%d" % [player.hp, player.invulnerable_ticks])
	var killed := false
	for _i in 30:
		# Press walking saber 1 tick before boss contact box overlaps Zero's hurtbox (dx <= 21.5).
		if boss.position.x - player.position.x <= 27.0:
			Input.action_press("move_right")
			Input.action_press(saber)
			await physics_frame
			_check(boss.hp == 2, "mid-dash saber killed boss 1 tick early before overlap")
			Input.action_release(saber)
			Input.action_release("move_right")
			await physics_frame
			killed = boss.hp == 0
			break
		await physics_frame
	_check(killed, "mid-dash walking saber did not kill boss (hp=%d)" % boss.hp)
	_check(absf(boss.position.x - player.position.x) <= 21.5,
		"mid-dash kill did not overlap contact box dx=%s" % absf(boss.position.x - player.position.x))
	_check(not boss.can_touch() and player.hp == FeelTuning.MAX_HP and player.invulnerable_ticks == 0,
		"mid-dash kill caused residual contact damage hp=%d invuln=%d" % [player.hp, player.invulnerable_ticks])
	await physics_frame
	await _assert_post_clear_stable(FeelTuning.MAX_HP, retries_before)
	print("AI03 defeat_mid_dash dx=%.2f hp=%d clear=%s" % [
		absf(boss.position.x - player.position.x), player.hp, stage.clear])


func _mutual_death_retry() -> void:
	# If Zero is already dying (death_ticks > 0) when an in-flight buster kills
	# Hellbat, the pending retry must rebuild Z15 live instead of latching clear
	# between physics ticks of a 30-FPS render frame. Test both tick parities.
	for parity in [0, 1]:
		label = "mutual_death_p%d" % parity
		await _enter_boss_room(true)
		for _w in parity:
			await physics_frame
		var boss = stage.boss
		var player: FeelPlayer = stage.player
		var retries_before: int = stage.retries
		var old_world: Node = stage.world
		var buster := player.action_for_weapon("buster")
		boss.hp = 2
		Input.action_press("move_right")
		for _i in 52:
			await physics_frame
		Input.action_release("move_right")
		# Fire buster toward Hellbat, then kill Zero while the shot is still airborne.
		Input.action_press(buster)
		await physics_frame
		Input.action_release(buster)
		await physics_frame
		_check(boss.hp == 2 and not get_nodes_in_group("player_buster").is_empty(),
			"buster did not launch before mutual death")
		player.kill()
		_check(player.death_ticks == 45, "player did not enter death sequence")
		var boss_died_while_dying := false
		for _i in 44:
			await physics_frame
			if boss.hp == 0:
				boss_died_while_dying = true
			_check(not stage.clear, "clear triggered while player was dying")
		_check(boss_died_while_dying, "in-flight buster did not kill boss during death_ticks")
		_check(await _await_rebuild(old_world, 30), "mutual death did not rebuild Z15")
		await _verify_clean_boss_reset(retries_before + 1)
		print("AI03 mutual_death_p%d rebuilt=ok clear=%s retries=%d" % [parity, stage.clear, stage.retries])


func _post_clear_actions() -> void:
	label = "post_clear_actions"
	await _enter_boss_room(true)
	stage.boss.take_damage(36, stage.player.position, "saber")
	for _i in 3:
		await physics_frame
	_check(stage.clear, "expected cleared stage before post-clear input checks")
	var old_id := current_scene.get_instance_id()
	await _send_unhandled("reset_lab")
	_check(await _await_scene_change(old_id), "post-clear R scene reload timed out")
	stage = current_scene
	_check(stage.scene_file_path == "res://scenes/repair_lab.tscn", "R did not reload repair_lab")
	_check(stage.zone == 0 and not stage.clear and stage.retries == 0 and stage.boss == null,
		"post-clear R did not reset stage zone=%d clear=%s retries=%d" % [stage.zone, stage.clear, stage.retries])

	await _enter_boss_room()
	stage.boss.take_damage(36, stage.player.position, "saber")
	for _i in 3:
		await physics_frame
	_check(stage.clear, "quick clear failed before menu return check")
	old_id = current_scene.get_instance_id()
	await _send_unhandled("ui_accept")
	_check(await _await_scene_change(old_id), "post-clear ui_accept menu switch timed out")
	_check(current_scene != null and current_scene.scene_file_path == "res://scenes/initial_menu.tscn",
		"post-clear ui_accept did not return to initial_menu (%s)" % [
			current_scene.scene_file_path if current_scene else "null"])
	_mix(777)
	print("AI03 post_clear_actions reload=ok menu_return=ok")


func _run() -> void:
	var session := root.get_node("SessionService")
	session.save_path = SAVE
	_write(SAVE, SAVE_BYTES)
	var mission_before := _read("user://checkpoint.json")
	var session_before := [session.tank_energy, session.crystals, JSON.stringify(session.checkpoint_data)]
	if not Factory.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await physics_frame
	stage = current_scene

	await _two_phase_cross_cycle()
	await _mid_fight_retries()
	await _defeat_full_two_phase()
	await _defeat_under_volley_saber()
	await _defeat_under_volley_buster()
	await _defeat_mid_dash()
	await _mutual_death_retry()
	await _projectile_isolation()
	await _post_clear_actions()

	_check(_read(SAVE) == SAVE_BYTES, "session save file modified")
	_check(_read("user://checkpoint.json") == mission_before, "mission checkpoint modified")
	var session_after := [session.tank_energy, session.crystals, JSON.stringify(session.checkpoint_data)]
	_check(session_after == session_before, "session inventory modified")

	print("BOSS REGRESSION checks=%d failures=%d trace=%d" % [checks, failures, trace])
	quit(1 if failures else 0)
