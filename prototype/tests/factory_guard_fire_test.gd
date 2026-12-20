extends SceneTree

# Observe real Z01 physics and projectile births. The start of physics_frame
# precedes actor updates, so a transition first observed at F1 happened at F0.
const Factory := preload("res://scripts/runtime/factory_map.gd")
const Guard := preload("res://scripts/factory_guard.gd")
const LEFT := Vector2(64, 433)
const PAN := Vector2(-110, 0)
var stage: Node
var guard: Guard
var player: FeelPlayer
var camera: Camera2D
var label: String
var tick: int
var aims: Array[int]
var shots: Array[int]
var cancelled: Array[int]
var bullet: ClassicEnemyProjectile
var checks := 0
var failures := 0
var trace := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	var muzzle := guard.global_position + Vector2(guard.direction * 13, -21)
	var view := Rect2(camera.get_screen_center_position() - Vector2(120, 64), Vector2(240, 144))
	push_error("Z01 %s F%d %s guard=%s muzzle=%s player=%s view=%s aims=%s cancel=%s shots=%s" % [
		label, tick, detail, guard.global_position, muzzle, player.position, view, aims, cancelled, shots])

func _born(node: Node) -> void:
	if node is ClassicEnemyProjectile:
		bullet = node
		shots.append(tick)
		_check(node.velocity == Vector2(120 * guard.direction, 0), "wrong velocity")
		_check(node.position.is_equal_approx(guard.position + Vector2(13 * guard.direction, -21)), "wrong muzzle")

func _setup(name: String, right := false) -> void:
	label = name
	aims.clear()
	shots.clear()
	cancelled.clear()
	tick = 0
	change_scene_to_file("res://scenes/repair_lab.tscn")
	# Scene replacement is deferred to a rendered frame. Start the six-tick
	# warmup after it completes, even when a render contains two physics ticks.
	await scene_changed
	for i in 6: await physics_frame
	stage = current_scene
	camera = stage.camera
	player = stage.player
	# Keep the test point fixed even for airborne, out-of-range and death cases.
	player.set_physics_process(false)
	player.position = Vector2(220, 433) if right else LEFT
	player.velocity = Vector2.ZERO
	for node in stage.world.get_children():
		if node is Guard:
			if node.origin == Vector2(160, 448):
				guard = node
			else:
				node.set_physics_process(false)
	guard.cooldown_ticks = 0
	if right: guard.direction = 1
	stage.world.child_entered_tree.connect(_born)

func _pan(offset: Vector2) -> void:
	camera.offset = offset
	camera.force_update_scroll()

func _step() -> void:
	var before := guard.state
	var pending := before == &"fire" and guard.state_ticks >= 20
	await physics_frame
	if guard.state == &"fire" and before != &"fire": aims.append(tick)
	if pending and guard.state != &"fire": cancelled.append(tick)
	trace = (trace * 31 + guard.state_ticks + 50 * shots.size()) % 1000000007
	tick += 1

func _report() -> void:
	print("GUARD Z01 %s aims=%s cancel=%s shots=%s" % [label, aims, cancelled, shots])

func _control(right: bool) -> void:
	await _setup("right" if right else "left", right)
	for i in 33:
		if i == 13: _pan(PAN)
		if i == 16:
			_check(is_instance_valid(bullet) and bullet.is_inside_tree(), "camera erased live bullet")
			_pan(Vector2.ZERO)
		await _step()
	_check(aims == [0] and shots == [12] and cancelled.is_empty(), "expected one F12 shot")
	_check(guard.state == &"patrol" and guard.cooldown_ticks == 75, "expected 75 tick recovery")
	_report()

func _interrupt(reason: String, start: int, restore := -1) -> void:
	await _setup("%s@%d restore=%d" % [reason, start, restore])
	var wall: StaticBody2D
	# After a full patrol (48 px at 28 px/s) the guard must have faced left
	# and crossed the original range again. Allow a turn and the 12-tick windup.
	var limit := restore + 125 if restore >= 0 else 36
	while tick < limit:
		if tick == start:
			match reason:
				"wall": wall = Factory.solid(stage.world, Rect2(110,404,8,44), false)
				"muzzle": _pan(PAN)
				"player": _pan(Vector2(90, 0))
				"hud": _pan(Vector2(0, 94))
				"below": _pan(Vector2(0, -50))
				"behind": player.position.x = 220
				"far": player.position.x = 30
				"high": player.position.y = 420
				"dead": player.kill()
				"removed": stage.world.remove_child(player)
		if tick == restore:
			if wall: wall.free()
			_pan(Vector2.ZERO)
		await _step()
		if tick == start + 1:
			_check(guard.state != &"fire", "invalid aim still active")
		if restore >= 0 and aims.size() >= 2 and tick > aims[1] + 16: break
	if reason == "removed": stage.world.add_child(player)
	if start == 0:
		_check(aims.is_empty(), "should never acquire")
	else:
		_check(not aims.is_empty() and aims[0] == 0 and cancelled == [start], "expected cancellation at F%d" % start)
	if restore < 0:
		_check(shots.is_empty(), "expected 0 shots")
	else:
		_check(aims.size() == 2 and aims[1] >= restore and shots == [aims[1] + 12], "expected 1 shot after fresh windup")
	_report()

func _edges() -> void:
	await _setup("camera edges")
	# Integral player coordinates and an integral muzzle make the half-open
	# boundaries exact. Use the real camera transform, including offsets.
	guard.position = Vector2(160,448)
	for sample in [
		[Vector2(64,0), true], [Vector2(65,0), false], # player at left
		[Vector2(-93,0), false], [Vector2(-92,0), true], # muzzle at right
		[Vector2(0,91), true], [Vector2(0,92), false], # muzzle at HUD
		[Vector2(0,-47), false], [Vector2(0,-46), true], # player at bottom
	]:
		_pan(sample[0])
		_check(guard._target_in_front(126,42) == sample[1], "edge offset=%s expected=%s" % sample)

func _check_patrol_frames() -> void:
	# The flat export had black bands through the torso in all four walk poses.
	var cached := guard.LIBRARY.load_motion(&"pantheon_hunter",9)
	_check(guard._motion != cached and guard._motion.tick_track == cached.tick_track, "motion cache or timing changed")
	for frame in [11,12,13,14]:
		var image := guard._motion.frames[frame].get_image()
		_check(image.get_pixel(0,0).a == 0, "opaque frame margin")
		for y in range(24,29):
			var count := 0
			for x in range(25,44):
				var pixel := image.get_pixel(x,y)
				if pixel.a > 0 and pixel != Color.BLACK: count += 1
			_check(count >= 15, "missing torso pixels in frame %d row %d" % [frame,y])

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_guard_fire_test.json"
	if not Factory.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	await _control(false)
	await _setup("patrol art")
	_check_patrol_frames()
	await _control(true)
	for reason in ["wall", "muzzle", "player", "hud", "below"]:
		await _interrupt(reason, 0)
		await _interrupt(reason, 1, 25)
	await _interrupt("wall", 1, 5)
	await _interrupt("wall", 12)
	await _interrupt("muzzle", 12)
	for reason in ["behind", "far", "high", "dead", "removed"]:
		await _interrupt(reason, 12)
	await _edges()
	print("GUARD RESULT checks=%d failures=%d trace=%d" % [checks, failures, trace])
	quit(1 if failures else 0)
