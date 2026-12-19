extends SceneTree

# AI04 regression: guards keep their world-space patrol on conveyor belts while
# the player keeps riding them. Every case uses the production guard script,
# the production floor builder (Factory.solid with constant_linear_velocity),
# FeelPlayer and the real Repair Factory zone 09. Nothing here re-implements
# the movement rules; the test only observes positions and states.
const Factory := preload("res://scripts/runtime/factory_map.gd")
const Guard := preload("res://scripts/factory_guard.gd")
const Enemy := preload("res://scripts/rmz_classic_enemy.gd")
const BELT_ZONE := 8
const BELT_ORIGIN := Vector2(950, 128)
const TOLERANCE := 1.0
const WALK := Enemy.HUNTER_WALK_SPEED
# A patrol of radius r reverses at most every 2r/WALK seconds; a quarter of that
# rejects per-tick flip-flopping without depending on the start phase.
const MIN_TURN_GAP := 12
# Highest per-tick world displacement for a walker at WALK plus float slack.
const MAX_STEP := WALK / 60.0 + 0.02

var checks := 0
var failures := 0
var trace := 0
var lab: Node2D
var lab_y := 4000.0
var dummy: Node2D
var stage: Node

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FACTORY CONVEYOR " + label)

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_conveyor_test.json"
	if not Factory.available():
		push_error("Restore the project snapshot before running factory_conveyor_test")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	for i in 4: await physics_frame
	stage = current_scene
	# Synthetic floors live far below the factory stage in the same world.
	lab = Node2D.new()
	root.add_child(lab)
	dummy = Node2D.new()
	dummy.position = Vector2(-10000, -10000)
	lab.add_child(dummy)
	await _synthetic_patrols()
	await _belt_edges()
	await _fire_on_belts()
	await _other_walkers()
	await _player_on_belts()
	await _zone_idle()
	await _zone_approach()
	await _zone_retry()
	print("CONVEYOR RESULT checks=%d failures=%d trace=%d" % [checks, failures, trace])
	quit(1 if failures else 0)

# --- helpers -----------------------------------------------------------------

func _floor(rect: Rect2, speed: float, one_way := true) -> StaticBody2D:
	var body := Factory.solid(lab, rect, one_way)
	body.constant_linear_velocity.x = speed
	return body

func _next_lane() -> float:
	lab_y += 200.0
	return lab_y

func _clear_lab() -> void:
	for child in lab.get_children():
		if child != dummy: child.free()

func _spawn_guard(parent: Node, feet: Vector2, radius := 12.0) -> Guard:
	var g := Guard.new()
	g.position = feet
	g.patrol_distance = radius
	parent.add_child(g)
	g.set_player_target(dummy)
	g.cooldown_ticks = 75
	return g

# Sample one actor per physics tick. Returns per-tick world positions and states.
func _record(g: Node2D, ticks: int, each := Callable()) -> Dictionary:
	var xs := PackedFloat32Array()
	var ys := PackedFloat32Array()
	var dirs := PackedInt32Array()
	var states: Array[StringName] = []
	var platform := 0.0
	for t in ticks:
		if each.is_valid(): each.call(t)
		await physics_frame
		if not is_instance_valid(g): break
		xs.append(g.global_position.x)
		ys.append(g.global_position.y)
		dirs.append(g.direction)
		states.append(g.state)
		if g.is_on_floor() and absf(g.get_platform_velocity().x) > absf(platform):
			platform = g.get_platform_velocity().x
		trace = (trace * 31 + roundi(g.global_position.x * 100.0)) % 1000000007
	return {"x": xs, "y": ys, "dir": dirs, "state": states, "platform": platform}

func _stats(r: Dictionary, origin: Vector2, radius: float, from := 0, to := -1) -> Dictionary:
	var xs: PackedFloat32Array = r.x
	if to < 0: to = xs.size()
	var lo := INF
	var hi := -INF
	var turns := 0
	var gap := 1 << 30
	var last_turn := -1
	var max_step := 0.0
	var stall := 0
	var longest_stall := 0
	var first_out := -1
	var moved := 0.0
	var patrol_ticks := 0
	var mismatch := 0
	var fire_drift := 0.0
	var fire_ticks := 0
	var lift := 0.0
	for t in range(from, to):
		var x: float = xs[t]
		lo = minf(lo, x)
		hi = maxf(hi, x)
		lift = maxf(lift, absf(r.y[t] - origin.y))
		var out := maxf(origin.x - radius - x, x - origin.x - radius)
		if out > TOLERANCE and first_out < 0: first_out = t
		if t == from: continue
		var dx: float = x - xs[t-1]
		max_step = maxf(max_step, absf(dx))
		if r.dir[t] != r.dir[t-1]:
			turns += 1
			if last_turn >= 0: gap = mini(gap, t - last_turn)
			last_turn = t
		if r.state[t] == &"fire" and r.state[t-1] == &"fire":
			fire_ticks += 1
			fire_drift = maxf(fire_drift, absf(dx))
		elif r.state[t] == &"patrol" and r.state[t-1] == &"patrol":
			patrol_ticks += 1
			moved += absf(dx)
			stall = stall + 1 if absf(dx) < 0.01 else 0
			longest_stall = maxi(longest_stall, stall)
			# Facing must match the walk, except on the tick that reverses it.
			if absf(dx) > 0.05 and signf(dx) != float(r.dir[t]) and r.dir[t] == r.dir[t-1]:
				mismatch += 1
	var count := to - from
	var tail := maxi(from, to - 600)
	var tail_lo := INF
	var tail_hi := -INF
	for t in range(tail, to):
		tail_lo = minf(tail_lo, xs[t])
		tail_hi = maxf(tail_hi, xs[t])
	return {
		"min": lo, "max": hi, "excess": maxf(0.0, maxf(origin.x - radius - lo, hi - origin.x - radius)),
		"turns": turns, "gap": gap if turns > 1 else -1, "step": max_step,
		"stall": longest_stall, "first_out": first_out, "ticks": count,
		"speed": moved * 60.0 / maxf(1, patrol_ticks), "mismatch": mismatch,
		"fire_ticks": fire_ticks, "fire_drift": fire_drift, "lift": lift,
		"tail_center": (tail_lo + tail_hi) / 2.0 - origin.x,
	}

func _report(id: String, label: String, origin: Vector2, belt: float, s: Dictionary) -> void:
	print("CONVEYOR %s %s origin=%s belt=%.1f min=%.2f max=%.2f excess=%.2f speed=%.2f turns=%d min_gap=%d max_step=%.3f stall=%d first_out=%d fire_ticks=%d fire_drift=%.3f lift=%.2f ticks=%d" % [
		id, label, origin, belt, s.min, s.max, s.excess, s.speed, s.turns, s.gap,
		s.step, s.stall, s.first_out, s.fire_ticks, s.fire_drift, s.lift, s.ticks])

# The full set of normal patrol expectations for one recorded window.
func _expect_patrol(id: String, s: Dictionary, ticks: int, radius := 12.0) -> void:
	_check(s.excess <= TOLERANCE, "%s left its patrol by %.2f px" % [id, s.excess])
	_check(s.first_out < 0, "%s first out of bounds at tick %d" % [id, s.first_out])
	_check(absf(s.speed - WALK) <= 1.0, "%s world walk speed %.2f" % [id, s.speed])
	_check(s.step <= MAX_STEP, "%s jumped %.3f px in one tick" % [id, s.step])
	_check(s.stall <= 2, "%s stalled for %d ticks" % [id, s.stall])
	_check(s.mismatch == 0, "%s faced away from its walk on %d ticks" % [id, s.mismatch])
	_check(s.lift <= 0.5, "%s left the floor line by %.2f px" % [id, s.lift])
	var expected := float(ticks) / (2.0 * radius / WALK * 60.0)
	_check(s.turns >= floori(expected * 0.8), "%s turned only %d times" % [id, s.turns])
	_check(s.gap < 0 or s.gap >= MIN_TURN_GAP, "%s flipped direction after %d ticks" % [id, s.gap])
	_check(absf(s.tail_center) <= TOLERANCE, "%s patrol centre drifted %.2f px" % [id, s.tail_center])

# --- T01, T06, T07, T08: open floors at different belt speeds ------------------

func _synthetic_patrols() -> void:
	var cases := [
		["T01", "static", 0.0],
		["T06", "east slow", 18.0], ["T06", "east factory", 36.0], ["T06", "east fast", 54.0],
		["T07", "west slow", -18.0], ["T07", "west factory", -36.0], ["T07", "west fast", -54.0],
		["T08", "east 72", 72.0], ["T08", "west 72", -72.0],
		["T08", "east 120", 120.0], ["T08", "west 120", -120.0],
	]
	for c in cases:
		var y := _next_lane()
		_floor(Rect2(0, y, 480, 16), c[2], c[2] != 0.0)
		var origin := Vector2(240, y)
		var g := _spawn_guard(lab, origin)
		var r := await _record(g, 1200)
		var s := _stats(r, origin, 12.0)
		_report(c[0], c[1], origin, r.platform, s)
		_check(is_equal_approx(r.platform, c[2]), "%s %s platform velocity %.1f" % [c[0], c[1], r.platform])
		_expect_patrol("%s %s" % [c[0], c[1]], s, 1200)
		_clear_lab()

# --- T09: seams, drops and walls at the end of a belt --------------------------

func _belt_edges() -> void:
	for speed in [36.0, -36.0, 120.0]:
		# Belt meets level static ground; the patrol straddles the seam.
		var y := _next_lane()
		_floor(Rect2(0, y, 240, 16), speed)
		_floor(Rect2(240, y, 240, 16), 0.0, false)
		var origin := Vector2(236, y)
		var g := _spawn_guard(lab, origin)
		var r := await _record(g, 1200)
		var s := _stats(r, origin, 12.0)
		_report("T09", "seam", origin, speed, s)
		_expect_patrol("T09 seam %.0f" % speed, s, 1200)
		_clear_lab()

		# Belt ends over a drop: the floor probe must turn before the feet leave it.
		y = _next_lane()
		_floor(Rect2(0, y, 240, 16), speed)
		origin = Vector2(236, y)
		g = _spawn_guard(lab, origin)
		g.direction = 1
		g._update_floor_probe()
		r = await _record(g, 1200)
		s = _stats(r, origin, 12.0)
		_report("T09", "drop", origin, speed, s)
		_check(s.lift <= 0.5 and g.is_on_floor(), "T09 drop %.0f fell off the belt" % speed)
		_check(s.max <= 240.0 + 0.5 and s.excess <= TOLERANCE, "T09 drop %.0f overran the end" % speed)
		_check(s.turns >= 15 and s.stall <= 2 and s.step <= MAX_STEP, "T09 drop %.0f stopped patrolling" % speed)
		_clear_lab()

		# Belt runs into a wall; the patrol endpoint lies inside the wall.
		y = _next_lane()
		_floor(Rect2(0, y, 240, 16), speed)
		_floor(Rect2(240, y - 64, 16, 80), 0.0, false)
		origin = Vector2(236 - 9, y)
		g = _spawn_guard(lab, origin)
		g.direction = 1
		g._update_floor_probe()
		r = await _record(g, 1200)
		s = _stats(r, origin, 12.0)
		_report("T09", "wall", origin, speed, s)
		_check(s.max <= 240.0 - 9.0 + 0.1, "T09 wall %.0f pressed into the wall" % speed)
		_check(s.excess <= TOLERANCE and s.lift <= 0.5, "T09 wall %.0f left its patrol" % speed)
		# On the tick that reverses at the wall, the carry the wall absorbed is
		# still compensated once, so that single step may reach twice the walk.
		_check(s.turns >= 15 and s.stall <= 2 and s.mismatch == 0, "T09 wall %.0f stuck or jittered" % speed)
		_check(s.step <= 2.0 * MAX_STEP and s.gap >= MIN_TURN_GAP, "T09 wall %.0f step %.3f gap %d" % [speed, s.step, s.gap])
		_clear_lab()

# --- T05: aiming and firing must not let the belt carry the guard -------------

func _fire_on_belts() -> void:
	for speed in [36.0, -36.0, 120.0, -120.0]:
		var y := _next_lane()
		_floor(Rect2(0, y, 480, 16), speed)
		var origin := Vector2(240, y)
		# The synthetic belt is far outside the real factory camera.
		var lane_camera := Camera2D.new()
		lane_camera.position = origin
		lab.add_child(lane_camera)
		lane_camera.make_current()
		var g := _spawn_guard(lab, origin)
		g.cooldown_ticks = 0
		var aim := Node2D.new()
		lab.add_child(aim)
		# Keep a target 60 px ahead of the guard's current facing and level with its chest.
		var follow := func(_t: int) -> void:
			if is_instance_valid(g): aim.global_position = g.global_position + Vector2(60 * g.direction, -15)
		g.set_player_target(aim)
		var shots := [0]
		var count := func(node: Node) -> void:
			if node is ClassicEnemyProjectile: shots[0] += 1
		lab.child_entered_tree.connect(count)
		var r := await _record(g, 600, follow)
		lab.child_entered_tree.disconnect(count)
		var s := _stats(r, origin, 12.0)
		_report("T05", "fire", origin, speed, s)
		_check(shots[0] >= 4 and s.fire_ticks >= 100, "T05 %.0f fired %d shots over %d ticks" % [speed, shots[0], s.fire_ticks])
		_check(s.fire_drift <= 0.01, "T05 %.0f slid %.3f px per tick while firing" % [speed, s.fire_drift])
		_check(s.excess <= TOLERANCE and s.first_out < 0, "T05 %.0f left its patrol by %.2f" % [speed, s.excess])
		stage.camera.make_current()
		_clear_lab()

# --- extensibility: other walkers and the deliberate opt-out -----------------

func _other_walkers() -> void:
	# Mettaur stands still on a belt like the hunter does while firing.
	var y := _next_lane()
	_floor(Rect2(0, y, 480, 16), 36.0)
	var m := Enemy.new() as RmzClassicEnemy
	m.kind = RmzClassicEnemy.Kind.METTAUR
	m.position = Vector2(240, y)
	lab.add_child(m)
	m.set_player_target(dummy)
	var r := await _record(m, 600)
	var s := _stats(r, Vector2(240, y), 0.0)
	_report("EXT", "mettaur", Vector2(240, y), r.platform, s)
	_check(s.excess <= TOLERANCE, "mettaur slid %.2f px on a belt" % s.excess)
	_clear_lab()

	# Counter-example: opting out restores the old ride-along drift, proving the
	# compensation is what holds the patrol and that the scenario reproduces AI04.
	y = _next_lane()
	_floor(Rect2(0, y, 480, 16), 36.0)
	var origin := Vector2(240, y)
	var g := Guard.new()
	g.position = origin
	g.patrol_distance = 12
	g.hold_against_conveyors = false
	lab.add_child(g)
	g.set_player_target(dummy)
	r = await _record(g, 1200)
	s = _stats(r, origin, 12.0)
	_report("NEG", "opt-out", origin, r.platform, s)
	_check(s.excess > 50.0 and s.turns == 0, "opt-out guard should ride the belt (excess %.2f)" % s.excess)
	_clear_lab()

# --- T10: the player still rides belts ----------------------------------------

func _player_dx(speed: float, action: String, ticks: int) -> Dictionary:
	var y := _next_lane()
	_floor(Rect2(0, y, 960, 16), speed, speed != 0.0)
	var p := FeelPlayer.new()
	p.position = Vector2(480, y - 15)
	p.fall_limit_y = y + 400
	lab.add_child(p)
	for i in 6: await physics_frame
	var start := p.global_position
	var left_floor := false
	var landed := false
	var dashed := false
	if action != "": Input.action_press(action)
	for t in ticks:
		await physics_frame
		if action == "jump" and t == 2: Input.action_release(action)
		if not p.is_on_floor(): left_floor = true
		elif left_floor: landed = true
		if p.state == "dash": dashed = true
	if action != "": Input.action_release(action)
	var dx := p.global_position.x - start.x
	var result := {"dx": dx, "left": left_floor, "landed": landed, "dashed": dashed, "floor": p.is_on_floor()}
	_clear_lab()
	await physics_frame
	return result

func _player_on_belts() -> void:
	var base := {}
	for action in ["", "move_right", "jump", "dash"]:
		base[action] = await _player_dx(0.0, action, 60)
	for speed in [36.0, -36.0]:
		var idle := await _player_dx(speed, "", 60)
		var walk := await _player_dx(speed, "move_right", 60)
		var jump := await _player_dx(speed, "jump", 60)
		var dash := await _player_dx(speed, "dash", 30)
		print("CONVEYOR T10 player belt=%.0f idle_dx=%.2f walk_dx=%.2f (static %.2f) jump_dx=%.2f (static %.2f) landed=%s dash_dx=%.2f (static %.2f) dashed=%s" % [
			speed, idle.dx, walk.dx, base["move_right"].dx, jump.dx, base["jump"].dx, jump.landed, dash.dx, base["dash"].dx, dash.dashed])
		_check(absf(idle.dx - speed) <= 1.5, "T10 idle player on %.0f belt moved %.2f" % [speed, idle.dx])
		_check(absf(walk.dx - base["move_right"].dx - speed) <= 1.5, "T10 walk on %.0f belt moved %.2f" % [speed, walk.dx])
		_check(jump.left and jump.landed and jump.floor, "T10 jump from %.0f belt did not land" % speed)
		_check(jump.left and absf(jump.dx - base["jump"].dx) > 1.0, "T10 jump from %.0f belt kept no carry" % speed)
		_check(dash.dashed and absf(dash.dx - base["dash"].dx - speed / 2.0) <= 1.5, "T10 dash on %.0f belt moved %.2f" % [speed, dash.dx])

# --- T02, T03, T12, T13: the real zone 09 encounter ---------------------------

func _zone_guard() -> Guard:
	var guards := get_nodes_in_group("enemy")
	_check(guards.size() == 1, "zone 09 should hold one guard")
	return guards[0] if guards.size() == 1 else null

func _zone_idle() -> void:
	stage._enter(BELT_ZONE)
	var g := _zone_guard()
	if g == null: return
	_check(g.origin == BELT_ORIGIN and g.patrol_distance == 12.0, "zone 09 patrol table changed")
	var spawn: Vector2 = stage.player.global_position
	var r := await _record(g, 3600)
	var first := _stats(r, BELT_ORIGIN, 12.0, 0, 1200)
	_report("T02", "zone09 1200", BELT_ORIGIN, r.platform, first)
	_expect_patrol("T02 zone 09", first, 1200)
	_check(is_equal_approx(r.platform, 36.0), "T02 zone 09 belt speed %.1f" % r.platform)
	var player_shift: float = stage.player.global_position.distance_to(spawn)
	print("CONVEYOR T03 player_shift=%.2f fire_ticks=%d" % [player_shift, first.fire_ticks])
	_check(player_shift <= 0.5, "T03 idle player moved %.2f px" % player_shift)
	_check(first.fire_ticks == 0 and not (&"fire" in r.state), "T03 guard fired at a distant player")
	var whole := _stats(r, BELT_ORIGIN, 12.0)
	_report("T12", "zone09 3600", BELT_ORIGIN, r.platform, whole)
	_expect_patrol("T12 zone 09", whole, 3600)

# --- T04, T05: the player walks into the encounter ----------------------------

func _zone_approach() -> void:
	stage._enter(BELT_ZONE)
	var g := _zone_guard()
	if g == null: return
	var p: FeelPlayer = stage.player
	# Step onto the belt left of the guard and let it carry the player into range.
	p.global_position = Vector2(872, 113)
	for i in 3: await physics_frame
	var keep_alive := func(t: int) -> void:
		p.hp = FeelTuning.MAX_HP
		if t == 0: Input.action_press("move_right")
		if t == 10: Input.action_release("move_right")
		if t == 300: p.global_position = Vector2(872, 113)
	var r := await _record(g, 600, keep_alive)
	Input.action_release("move_right")
	var s := _stats(r, BELT_ORIGIN, 12.0)
	_check(s.fire_ticks >= 30, "T04 guard aimed for only %d ticks" % s.fire_ticks)
	_report("T04", "approach", BELT_ORIGIN, r.platform, s)
	var resumed := false
	var fired := false
	for t in r.state.size():
		if r.state[t] == &"fire": fired = true
		elif fired: resumed = true
	_check(fired and resumed, "T04 guard should fire and resume patrol (fired=%s resumed=%s)" % [fired, resumed])
	_check(s.fire_drift <= 0.01, "T05 zone 09 guard slid %.3f px per tick while firing" % s.fire_drift)
	_check(s.excess <= TOLERANCE and s.first_out < 0, "T04 guard left its patrol by %.2f" % s.excess)
	_check(s.step <= MAX_STEP and s.lift <= 0.5, "T04 guard teleported or left the floor")
	# Walk away and confirm the patrol settles back without drift.
	p.global_position = Vector2(54, 113)
	var after := _stats(await _record(g, 900), BELT_ORIGIN, 12.0, 300)
	_report("T04", "resume", BELT_ORIGIN, 36.0, after)
	_expect_patrol("T04 resume", after, 600)

# --- T11: death and retry rebuild a fresh, correctly initialised guard --------

func _zone_retry() -> void:
	stage._enter(BELT_ZONE)
	var old := _zone_guard()
	if old == null: return
	for i in 300: await physics_frame
	var retries: int = stage.retries
	stage.player.kill()
	var g: Guard = null
	for i in 240:
		await physics_frame
		if not is_instance_valid(old):
			var guards := get_nodes_in_group("enemy")
			if guards.size() == 1:
				g = guards[0]
				break
	_check(g != null and stage.retries == retries + 1, "T11 retry did not rebuild the zone")
	if g == null: return
	print("CONVEYOR T11 retry origin=%s position=%s state=%s direction=%d radius=%.1f cooldown=%d hold=%s" % [
		g.origin, g.global_position, g.state, g.direction, g.patrol_distance, g.cooldown_ticks, g.hold_against_conveyors])
	_check(g.origin == BELT_ORIGIN and g.global_position.distance_to(BELT_ORIGIN) <= 1.0, "T11 guard respawn position")
	_check(g.state == &"patrol" and g.direction == -1 and g.patrol_distance == 12.0, "T11 guard state, facing or radius")
	_check(g.hold_against_conveyors and g.cooldown_ticks > 60, "T11 guard conveyor hold or cooldown")
	var s := _stats(await _record(g, 1200), BELT_ORIGIN, 12.0)
	_report("T11", "after retry", BELT_ORIGIN, 36.0, s)
	_expect_patrol("T11 after retry", s, 1200)
