extends SceneTree

# LV01: Fixed-speed (RUN_SPEED = 120 px/s) early / mid / late takeoff tolerance
# and failure-boundary regression for Repair Factory low-ceiling, spike, and pit jumps.
const Audit := preload("res://tests/factory_jump_audit.gd")
const Guard := preload("res://scripts/factory_guard.gd")

var stage: Node
var player: FeelPlayer
var checks := 0
var failures := 0
var trace := 0
var probes := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok:
		return
	failures += 1
	push_error("LV01 FAIL %s" % detail)


func _mix(value: int) -> void:
	trace = (trace * 131 + (value & 0x7fffffff)) % 1000000007


func _release_all() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down", "jump", "dash"]:
		Input.action_release(act)


func _enter_zone(z: int) -> void:
	_release_all()
	stage._enter(z)
	await physics_frame
	for child in stage.world.get_children():
		if child is Guard:
			child.set_physics_process(false)
			child.collision_layer = 0
			child.collision_mask = 0
			for sub in child.get_children():
				if sub is Area2D:
					sub.monitoring = false
	player = stage.player


# Ground the player cleanly at desired_depart_x and jump at fixed RUN_SPEED (120 px/s).
# Because SceneTree physics_frame resumes before Phase.INPUT, wait 1 neutral tick after
# releasing keys, sample floor contact and belt velocity at desired_depart_x, then place
# the player 1 tick back at pre_x so the jump fires right on desired_depart_x.
func _probe_jump(z: int, desired_depart_x: float, floor_y: float, dir: int,
		target_x_min: float, target_x_max: float, target_y_min: float, target_y_max: float,
		hold_after_land: int = 0) -> Dictionary:
	probes += 1
	_release_all()
	await physics_frame
	player.hp = 16
	player.death_ticks = 0
	player.hurt_ticks = 0
	player.dash_ticks = 0
	player.velocity = Vector2(0.0, 60.0)
	player.position = Vector2(desired_depart_x, floor_y - 15.0)
	await physics_frame
	if player.death_ticks > 0 or not player.is_on_floor():
		await _enter_zone(z)
		return {
			"ok": false, "reason": "bad_start", "depart_x": desired_depart_x, "departed": false,
			"bonk": false, "land_x": 0.0, "land_y": 0.0, "final_x": 0.0, "final_y": 0.0, "support": 0.0,
		}
	var belt_vx := player.get_platform_velocity().x
	# Compensate the single pre-jump movement tick so actual depart_x lands right on desired_depart_x.
	var step_dx := (float(dir) * 120.0 + belt_vx) / 60.0
	var pre_x := desired_depart_x - step_dx
	# Verify pre_x is grounded too; if past left edge of a narrow pad, jump from desired_depart_x directly.
	player.position = Vector2(pre_x, floor_y - 15.0)
	player.velocity = Vector2(0.0, 60.0)
	await physics_frame
	if player.death_ticks > 0 or not player.is_on_floor():
		if player.death_ticks > 0:
			await _enter_zone(z)
		player.hp = 16
		player.death_ticks = 0
		player.position = Vector2(desired_depart_x, floor_y - 15.0)
		player.velocity = Vector2(0.0, 60.0)
		await physics_frame
		pre_x = desired_depart_x
	player.position = Vector2(pre_x, floor_y - 15.0)
	player.previous_axis = float(dir)
	player.run_start_ticks = 0
	player.velocity = Vector2(float(dir) * 120.0, 0.0)

	var act := "move_right" if dir > 0 else "move_left"
	Input.action_press(act)
	Input.action_press("jump")
	var start_retries: int = stage.retries
	var departed := false
	var depart_tick := -1
	var depart_x := pre_x
	var bonked := false
	var landed := false
	var died := false
	var land_feet := Vector2.ZERO
	var support := 0.0
	var prev_x := pre_x
	for t in range(1, 95):
		await physics_frame
		if stage.retries > start_retries or player.death_ticks > 0:
			died = true
			break
		var feet := player.position + Vector2(0, 15.0)
		if not departed and player.velocity.y < 0.0:
			departed = true
			depart_tick = t
			depart_x = prev_x
		if player.is_on_ceiling():
			bonked = true
		if departed and t > depart_tick and player.velocity.y >= 0.0 and player.is_on_floor():
			landed = true
			land_feet = feet
			var span := Audit._support(stage.world, stage.map.size.x, roundi(feet.y), feet.x, 7.5)
			if span.y > span.x:
				support = maxf(0.0, minf(feet.x + 7.5, float(span.y)) - maxf(feet.x - 7.5, float(span.x)))
			break
		prev_x = feet.x
	if landed and not died and hold_after_land > 0:
		Input.action_release("jump")
		for _h in hold_after_land:
			await physics_frame
			if stage.retries > start_retries or player.death_ticks > 0:
				died = true
				break
	_release_all()
	var final_feet := player.position + Vector2(0, 15.0)
	if died:
		await _enter_zone(z)
		return {"ok": false, "reason": "died", "depart_x": depart_x, "departed": departed, "bonk": bonked,
			"land_x": land_feet.x, "land_y": land_feet.y, "final_x": final_feet.x, "final_y": final_feet.y, "support": support}
	if not landed:
		return {"ok": false, "reason": "no_land", "depart_x": depart_x, "departed": departed, "bonk": bonked,
			"land_x": land_feet.x, "land_y": land_feet.y, "final_x": final_feet.x, "final_y": final_feet.y, "support": 0.0}
	var in_target := land_feet.x >= target_x_min and land_feet.x <= target_x_max \
		and land_feet.y >= target_y_min and land_feet.y <= target_y_max
	if hold_after_land > 0:
		in_target = in_target and final_feet.x >= target_x_min and final_feet.x <= target_x_max \
			and final_feet.y >= target_y_min and final_feet.y <= target_y_max
	var short := (land_feet.x < target_x_min) if dir > 0 else (land_feet.x > target_x_max)
	var reason := "pass" if in_target else ("short" if short else "miss")
	return {
		"ok": in_target,
		"reason": reason,
		"depart_x": depart_x,
		"departed": departed,
		"bonk": bonked,
		"land_x": land_feet.x,
		"land_y": land_feet.y,
		"final_x": final_feet.x,
		"final_y": final_feet.y,
		"support": support,
	}


func _check_trio(label: String, z: int, floor_y: float, dir: int,
		early_x: float, mid_x: float, late_x: float,
		tx0: float, tx1: float, ty0: float, ty1: float,
		min_support: float = 4.0, hold_after: int = 0) -> void:
	await _enter_zone(z)
	var names := ["early", "mid", "late"]
	var xs := [early_x, mid_x, late_x]
	var parts: Array[String] = []
	for i in 3:
		var r := await _probe_jump(z, xs[i], floor_y, dir, tx0, tx1, ty0, ty1, hold_after)
		var ok := bool(r.ok) and bool(r.departed) and float(r.support) >= min_support
		_check(ok, "%s %s@%.1f (depart=%.1f) reason=%s land=(%.1f,%.1f) sup=%.2f bonk=%s" % [
			label, names[i], xs[i], float(r.depart_x), String(r.reason),
			float(r.land_x), float(r.land_y), float(r.support), str(r.bonk)
		])
		_mix(roundi(float(r.depart_x) * 10.0) + roundi(float(r.land_x) * 10.0) + roundi(float(r.support) * 100.0))
		parts.append("%s=%.1f->(%.1f,%.0f) sup=%.1f" % [names[i], float(r.depart_x), float(r.land_x), float(r.land_y), float(r.support)])
	print("TOLERANCE %s: %s" % [label, " | ".join(parts)])


func _check_fail(label: String, z: int, floor_y: float, dir: int, fail_x: float,
		tx0: float, tx1: float, ty0: float, ty1: float, expect_death: bool) -> void:
	await _enter_zone(z)
	var r := await _probe_jump(z, fail_x, floor_y, dir, tx0, tx1, ty0, ty1)
	if expect_death:
		_check(String(r.reason) == "died", "%s boundary@%.1f expected died got %s (land=%.1f,%.1f)" % [
			label, fail_x, String(r.reason), float(r.land_x), float(r.land_y)
		])
	else:
		_check(not bool(r.ok) and String(r.reason) != "died", "%s non-lethal boundary@%.1f expected safe miss got %s" % [
			label, fail_x, String(r.reason)
		])
	_mix(roundi(fail_x) * 7 + (1 if expect_death else 2))


func _test_all_jumps() -> void:
	# 1. Z09 j210 (QA02 #1): low ceiling y=64 + SPIKE[144,192), PAD [168,192)@128 + EAST [192,352)@128.
	await _check_trio("Z09 j210", 8, 128.0, 1, 116.0, 131.0, 150.0, 160.5, 352.0, 127.0, 129.0, 4.0)
	await _check_fail("Z09 j210 early-spike", 8, 128.0, 1, 110.0, 160.5, 352.0, 127.0, 129.0, true)

	# 2. Z09 j420 from y=128 EAST belt: low ceiling y=64 + dy=-16 step up + SPIKE[352,400), PAD [376,400)@112.
	await _check_trio("Z09 j420 (y128)", 8, 128.0, 1, 332.0, 345.0, 357.0, 368.5, 560.0, 111.0, 113.0, 4.0)
	await _check_fail("Z09 j420 early-spike", 8, 128.0, 1, 324.0, 368.5, 560.0, 111.0, 113.0, true)

	# 3. Z09 j625 (y112 -> y128 over SPIKE[560,608)).
	await _check_trio("Z09 j625", 8, 112.0, 1, 518.0, 545.0, 565.0, 600.5, 768.0, 127.0, 129.0, 4.0)
	await _check_fail("Z09 j625 early-spike", 8, 112.0, 1, 504.0, 600.5, 768.0, 127.0, 129.0, true)

	# 4. Z09 j888 (lowest ceiling y=80 / 18 px headroom + SPIKE[816,864), PAD [816,848)@128).
	await _check_trio("Z09 j888", 8, 128.0, 1, 817.0, 832.0, 853.0, 856.5, 1024.0, 127.0, 129.0, 4.0)
	# Verify early ceiling bonk at x=814..815 drops safely onto PAD [816,848) instead of dying on spikes.
	await _check_fail("Z09 j888 bonk-safe", 8, 128.0, 1, 815.0, 856.5, 1024.0, 127.0, 129.0, false)

	# 5. Z09 j1090 (ceiling y=48 + SPIKE[1024,1072), PAD [1024,1052)@128 flush right of EAST[864,1024)).
	await _check_trio("Z09 j1090", 8, 128.0, 1, 998.0, 1024.0, 1057.0, 1064.5, 1184.0, 127.0, 129.0, 4.0)
	await _check_fail("Z09 j1090 early-spike", 8, 128.0, 1, 990.0, 1064.5, 1184.0, 127.0, 129.0, true)

	# 6. Z03 j636 & j694 (QA02 #2: narrow 32 px native step [624,656)@128 + delayed brake against x=656 wall).
	await _check_trio("Z03 j636", 2, 160.0, 1, 554.0, 584.0, 616.0, 616.5, 656.0, 127.0, 129.0, 4.0, 0)
	await _check_trio("Z03 j636 delay-brake", 2, 160.0, 1, 554.0, 584.0, 616.0, 616.5, 656.0, 127.0, 129.0, 4.0, 15)
	await _check_fail("Z03 j636 early-safe", 2, 160.0, 1, 546.0, 616.5, 656.0, 127.0, 129.0, false)
	await _check_trio("Z03 j694 (off 32px)", 2, 128.0, 1, 620.0, 636.0, 648.0, 648.5, 720.0, 95.0, 97.0, 4.0)

	# 7. Z04 all 3 identical low-ceiling (y=16) + 128 px pit pairs with widened 64 px pads.
	for i in 3:
		var shift := float(i * 192)
		await _check_trio("Z04 pit%d onto" % (i + 1), 3, 96.0, 1,
			70.0 + shift, 96.0 + shift, 118.0 + shift,
			136.5 + shift, 215.5 + shift, 95.0, 97.0, 4.0)
		await _check_trio("Z04 pit%d off" % (i + 1), 3, 96.0, 1,
			166.0 + shift, 190.0 + shift, 214.0 + shift,
			232.5 + shift, 311.5 + shift, 95.0, 97.0, 4.0)
	await _check_fail("Z04 pit1 early-pit", 3, 96.0, 1, 64.0, 136.5, 215.5, 95.0, 97.0, true)

	# 8. Z11 256 px pit (high ceiling, full 82 px jump): j208, j336 (zero late overshoot!), j416.
	await _check_trio("Z11 j208", 10, 112.0, 1, 90.0, 120.0, 150.0, 168.5, 239.5, 111.0, 113.0, 4.0)
	await _check_trio("Z11 j336 (no overshoot)", 10, 112.0, 1, 245.0, 274.0, 302.0, 304.5, 391.5, 111.0, 113.0, 4.0)
	await _check_trio("Z11 j416", 10, 112.0, 1, 314.0, 350.0, 390.0, 392.5, 656.0, 111.0, 113.0, 4.0)
	await _check_fail("Z11 j208 early-pit", 10, 112.0, 1, 84.0, 168.5, 239.5, 111.0, 113.0, true)

	# 9. Z12 low ceiling (y=32) + 160 px pit: j112 (last-pixel support 8.47 px) & j200 (early_x=85 is earliest >=4 px support).
	await _check_trio("Z12 j112", 11, 112.0, 1, 24.0, 48.0, 70.0, 80.5, 151.5, 111.0, 113.0, 4.0)
	await _check_trio("Z12 j200", 11, 112.0, 1, 85.0, 116.0, 148.0, 152.5, 224.0, 111.0, 113.0, 4.0)

	# 10. Z02 low ceiling (y=176) + 96 px pit: j304 (last-pixel support 4.47 px) & j382.
	await _check_trio("Z02 j304", 1, 256.0, 1, 202.0, 232.0, 262.0, 268.5, 339.5, 255.0, 257.0, 4.0)
	await _check_trio("Z02 j382", 1, 256.0, 1, 278.0, 306.0, 338.0, 344.5, 416.0, 255.0, 257.0, 4.0)
	await _check_fail("Z02 j304 early-pit", 1, 256.0, 1, 196.0, 268.5, 339.5, 255.0, 257.0, true)

	# 11. Z10 bottom pad closes the [202,224) drop-through pit trap under WEST[128,224)@496.
	await _enter_zone(9)
	player.position = Vector2(212.0, 496.0 - 15.0)
	player.velocity = Vector2(0.0, 60.0)
	await physics_frame
	Input.action_press("move_down")
	Input.action_press("jump")
	var start_retries: int = stage.retries
	var z10_ok := false
	for _t in 45:
		await physics_frame
		if stage.retries > start_retries or player.death_ticks > 0:
			break
		var feet := player.position + Vector2(0, 15.0)
		if player.is_on_floor() and feet.y >= 591.0 and feet.y <= 593.0:
			z10_ok = true
			break
	_release_all()
	_check(z10_ok, "Z10 drop-through at x=212 failed to land on bottom pad (y=%.1f)" % (player.position.y + 15.0))
	_mix(592 if z10_ok else 0)


func _test_counterexamples() -> void:
	var detected: Array[String] = []

	# Counterexample 1: Removing the new Z09 j210 pad [180,128,24] reproduces spike death at depart_x=120.
	await _enter_zone(8)
	var removed := false
	for child in stage.world.get_children():
		if child is OneWayPlatform and is_equal_approx(child.position.x, 180.0):
			child.free()
			removed = true
			break
	_check(removed, "Counterexample setup failed to locate Z09 j210 pad")
	var r_ce1 := await _probe_jump(8, 120.0, 128.0, 1, 160.5, 352.0, 127.0, 129.0)
	if String(r_ce1.reason) == "died":
		detected.append("z09_j210_unpadded")
	_check(String(r_ce1.reason) == "died", "Counterexample z09_j210_unpadded expected died got %s" % String(r_ce1.reason))

	# Counterexample 2: Reverting Z11 PAD3 back to 48 px [312,360) reproduces late overshoot pit death at x=294.
	await _enter_zone(10)
	var shrunk := false
	for child in stage.world.get_children():
		if child is OneWayPlatform and is_equal_approx(child.position.x, 348.0):
			child.free()
			var old_pad := OneWayPlatform.new()
			old_pad.position = Vector2(336.0, 115.0)
			old_pad.platform_size.x = 48.0
			stage.world.add_child(old_pad)
			shrunk = true
			break
	_check(shrunk, "Counterexample setup failed to locate Z11 PAD3")
	var r_ce2 := await _probe_jump(10, 294.0, 112.0, 1, 304.5, 367.5, 111.0, 113.0)
	if String(r_ce2.reason) == "died":
		detected.append("z11_j336_overshoot")
	_check(String(r_ce2.reason) == "died", "Counterexample z11_j336_overshoot expected died got %s" % String(r_ce2.reason))

	print("TOLERANCE counterexamples detected: %s" % ", ".join(detected))


func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_jump_tolerance_test.json"
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	for _i in 4:
		await physics_frame
	stage = current_scene
	await _test_all_jumps()
	await _test_counterexamples()
	print("TOLERANCE RESULT probes=%d checks=%d failures=%d trace=%d" % [probes, checks, failures, trace])
	quit(1 if failures else 0)
