extends SceneTree

# LV02. Every way down in the factory's tall zones: drop through each one-way
# cell, walk off each edge, let go of each ladder. The camera must show the
# landing in time, keep Zero in view, and never snap or turn back.
const Audit := preload("res://tests/factory_jump_audit.gd")
const TALL := [0, 1, 2, 3, 7, 9, 10, 12]
const HUD := 16
const FIGURE := 42 # Falling pose, feet to hair.
const MIN_FALL := 20
const SHOWN_AT_LEAVE := 98 # Deepest landing a waiting player must already see.
const LEAD := 12 # Otherwise, frames between seeing the landing and touching it.
const FALL_SPEED := 8
const CLIMB_SPEED := 6
const SETTLE := 34

var stage: Node2D
var zone := 0
var failures := 0
var checks := 0
var held: Array[StringName] = []
var worst := {"lead": 999, "speed": 0}
var count := {"drop": 0, "walk": 0, "let_go": 0, "climb": 0, "hop": 0}
var trace := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FACTORY CAMERA " + what)

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_camera_test.json"
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await _frames(4)
	stage = current_scene
	for index: int in TALL:
		zone = index
		await _enter()
		await _descents()
		await _ladders()
	await _hop()
	await _death()
	for kind: String in count: _check(count[kind] > 0, "no %s case ran" % kind)
	print("CAMERA RESULT drops=%d walks=%d let_go=%d climbs=%d min_lead=%d max_speed=%d checks=%d failures=%d trace=%d" % [
		count.drop, count.walk, count.let_go, count.climb, worst.lead, worst.speed, checks, failures, trace])
	quit(1 if failures else 0)

func _descents() -> void:
	var map: RefCounted = stage.map
	var tops := {} # Vector2i(cell x, feet y) -> can drop through
	for cell: Vector2i in map.grid:
		var attr: int = map.grid[cell]
		if attr in [1, map.WEST, map.EAST, map.CAP, map.CAP_SIDE] and _open(cell + Vector2i.UP) and _open(cell + Vector2i.UP * 2):
			tops[Vector2i(cell.x, cell.y * 16)] = attr != 1
	for pad: Array in stage.PADS.get(zone, []):
		for x in range(ceili(pad[0] / 16.0), (pad[0] + pad[2]) / 16): tops[Vector2i(x, pad[1])] = true
	var keys := tops.keys()
	keys.sort()
	for top: Vector2i in keys:
		if tops[top]: await _descend("drop", top.x * 16 + 8, top.y, 0)
		for side: int in [-1, 1]:
			var next := top + Vector2i(side, 0)
			if next.x < 0 or next.x >= map.size.x / 16 or tops.has(next): continue
			if _open(Vector2i(next.x, top.y / 16)) and _open(Vector2i(next.x, top.y / 16 - 1)):
				await _descend("walk", top.x * 16 + 8, top.y, side)

func _open(cell: Vector2i) -> bool:
	return cell.y > 0 and stage.map.grid.get(cell, 0) not in [1, stage.map.PIT, stage.map.SPIKE]

func _descend(kind: String, x: int, feet: int, side: int) -> void:
	var player := await _place(Vector2(x, feet), kind == "let_go")
	if not player or (kind == "let_go") != (player.ladder != null): return
	if kind != "let_go" and (not player.is_on_floor() or absf(_feet(player).y - feet) > 2): return
	var info := "Z%02d %s (%d,%d)" % [zone + 1, kind, x, feet]
	var from := _feet(player)
	if side: _press([&"move_right" if side > 0 else &"move_left"])
	else: _press([&"move_down", &"jump"])
	var views: Array[Vector2i] = []
	var air := false
	var last := _view()
	var speed := 0
	var hidden := 0
	var back := 0
	for i in 200:
		await physics_frame
		if i == 2 and not side: _release()
		if not _alive(player): return
		var view := _view()
		if not air:
			if player.is_on_floor() or player.ladder:
				from = _feet(player)
				last = view
				if i > 40: return
				continue
			air = true
		views.append(view)
		speed = maxi(speed, absi(view.y - last.y))
		back = maxi(back, last.y - view.y)
		last = view
		var body := _feet(player)
		if body.y > view.y + 160 or body.y - (FIGURE if view.y > 0 else 30) < view.y + HUD: hidden += 1
		if player.is_on_floor(): break
	_release()
	if not air or not player.is_on_floor(): return
	var land := Vector2i(_feet(player).round())
	var fall := land.y - roundi(from.y)
	if fall < MIN_FALL: return
	for i in 8: # Not longer: a belt may carry Zero over another drop.
		await physics_frame
		if not _alive(player) or not player.is_on_floor(): break
		back = maxi(back, last.y - _view().y)
		last = _view()
	var span := Audit._support(stage.world, stage.map.size.x, land.y, player.position.x, 7.5)
	if span.y <= span.x: return # Carried off the ledge on the landing frame.
	count[kind] += 1
	var lead := -1
	for i in range(views.size() - 1, -1, -1):
		var seen := Audit.measure(views[i], span, roundi(from.x), land)
		if seen.missing_x + seen.above + seen.below > 0: break
		lead += 1
	info += " fall=%d lead=%d/%d speed=%d back=%d hidden=%d" % [fall, lead, views.size() - 1, speed, back, hidden]
	if lead < views.size() - 1: worst.lead = mini(worst.lead, lead)
	worst.speed = maxi(worst.speed, speed)
	trace = hash([trace, info])
	_check(hidden == 0, info + " Zero left the view")
	_check(lead >= mini(LEAD, views.size() - 1), info + " landing shown too late")
	if kind == "drop" and zone != 0 and fall <= SHOWN_AT_LEAVE:
		_check(lead >= views.size() - 2, info + " landing hidden while waiting to drop")
	_check(speed <= FALL_SPEED, info + " camera snapped")
	_check(back <= 1, info + " camera turned back")

func _ladders() -> void:
	for ladder: ClimbLadder in get_nodes_in_group("ladder"):
		var x := int(ladder.position.x)
		var top := int(ladder.position.y)
		for feet in range(top + 40, top + int(ladder.height), 24): await _descend("let_go", x, feet, 0)
		await _climb(Vector2(x, top + ladder.height - 6), &"move_up")
		await _climb(Vector2(x, top + 40), &"move_down")

func _climb(feet: Vector2, action: StringName) -> void:
	var player := await _place(feet, true)
	if not player or not player.ladder: return
	var info := "Z%02d %s (%d,%d)" % [zone + 1, action, feet.x, feet.y]
	var last := _view()
	var speed := 0
	var back := 0
	var way := -1 if action == &"move_up" else 1
	_press([action])
	for i in 400:
		await physics_frame
		if not _alive(player): break
		if not player.ladder: break # What follows is a fall, covered above.
		var view := _view()
		speed = maxi(speed, absi(view.y - last.y))
		back = maxi(back, (last.y - view.y) * way)
		last = view
	_release()
	count.climb += 1
	trace = hash([trace, info, speed, back])
	_check(speed <= CLIMB_SPEED and back <= 1, info + " climb speed=%d back=%d" % [speed, back])

# A jump that comes back to the same platform must not swing the view.
func _hop() -> void:
	zone = 9
	await _enter()
	var player := await _place(Vector2(150, 320 - 176), false)
	var rest := _view().y
	_check(rest > 144 - 95 and rest + 160 >= 224 + 2, "Z10 next belt is hidden while waiting, view %d" % rest)
	_press([&"jump"])
	var top := rest
	for i in 60:
		await physics_frame
		top = mini(top, _view().y)
		_check(_view().y <= rest, "Z10 hop pushed the view down to %d" % _view().y)
		if i > 3 and player.is_on_floor(): break
	_release()
	count.hop += 1
	_check(top < rest and _view().y == rest, "Z10 hop ended at %d, not %d" % [_view().y, rest])

# Dying in mid-fall freezes the view until the retry.
func _death() -> void:
	await _enter()
	var player := await _place(Vector2(150, 320), false)
	_press([&"move_down", &"jump"])
	await _frames(14)
	_release()
	var before := _view()
	player.kill()
	for i in 20:
		await physics_frame
		_check(_view() == before, "Z10 death moved the view from %s to %s" % [before, _view()])
	await _frames(40)
	_check(stage.retries > 0 and stage.look <= 17, "Z10 retry kept the old view offset %d" % stage.look)

func _enter() -> void:
	_release()
	stage._enter(zone)
	for guard in get_nodes_in_group("enemy"): guard.free()
	await _frames(3)

func _alive(player: Variant) -> bool:
	return is_instance_valid(player) and stage.zone == zone and stage.player == player and player.death_ticks == 0

# Puts the player at rest and lets the camera settle there.
func _place(feet: Vector2, on_ladder: bool) -> FeelPlayer:
	_release()
	if not _alive(stage.player): await _enter()
	var player: FeelPlayer = stage.player
	player._detach_ladder()
	player._restore_drop_collisions()
	player.ladder_detach_ticks = 0
	player.velocity = Vector2.ZERO
	player.position = feet - Vector2(0, 15)
	if on_ladder:
		_press([&"move_up"])
		await _frames(2)
		_release()
	await _frames(SETTLE)
	return player if _alive(player) else null

func _feet(player: FeelPlayer) -> Vector2:
	return player.position + Vector2(0, 15)

func _view() -> Vector2i:
	return Vector2i(stage.camera.get_screen_center_position().round()) - Vector2i(120, 80)

func _press(actions: Array[StringName]) -> void:
	for action in actions: Input.action_press(action)
	held.append_array(actions)

func _release() -> void:
	for action in held: Input.action_release(action)
	held.clear()

func _frames(count_: int) -> void:
	for i in count_: await physics_frame
