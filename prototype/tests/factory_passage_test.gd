extends SceneTree

const Map := preload("res://scripts/runtime/factory_map.gd")
const Passage := preload("res://scripts/runtime/factory_passage.gd")
const Kind := Passage.Kind
const ROUTE := [
	Kind.HALL, Kind.HALL, Kind.HALL, Kind.SHUTTER, Kind.SHUTTER, Kind.LOCK, Kind.SHUTTER,
	Kind.HALL, Kind.DROP, Kind.BEND, Kind.HALL, Kind.LADDER, Kind.SHUTTER, Kind.BOSS,
]
var stage: Node
var checks := 0
var failures := 0
var trace := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Z%02d gate=%d %s" % [stage.zone+1,stage.gate_ticks,message])

func _crossing(z: int) -> void:
	stage._enter(z)
	for i in 4: await physics_frame
	var old = stage.world
	var door: Passage = stage.passage
	var p: FeelPlayer = stage.player
	var goal: Vector2 = Map.ZONES[z][3]
	_check(door.outgoing == ROUTE[z] and door.goal == goal, "wrong departure")
	_check(door.opening == 0 and stage.gate_ticks == 0, "gate already open")
	if z == 11:
		# Z12 can only exit by actually catching the ladder.
		p.position = Vector2(200,27)
		await physics_frame
		_check(stage.gate_ticks == 0, "airborne shortcut")
		p.position = Vector2(200,97)
		Input.action_press("jump")
		Input.action_press("move_up")
	else:
		p.position = goal - Vector2(0,15)
		if z == 8: Input.action_press("move_down")
	if z == 5:
		for i in 12: await physics_frame
		_check(door.locked and door.opening == 0 and stage.gate_ticks == 0, "guard bypass")
		_check(door.get_child_count() == 1, "missing shutter barrier")
		get_first_node_in_group("enemy").force_defeat()
	var climbed := false
	var lift := 0
	var pending := 0
	var scroll := 0.0
	for i in 110:
		await physics_frame
		if stage.world != old: break
		climbed = climbed or p.ladder != null
		lift = maxi(lift, door.opening)
		pending = maxi(pending, stage.gate_ticks)
		scroll = p.position.x - stage.camera.get_screen_center_position().x + 120
	for a in ["jump","move_up","move_down"]: Input.action_release(a)
	_check(stage.zone == z+1 and not is_instance_valid(old), "did not advance once")
	if stage.zone != z+1: return
	if z in [8,11]: _check(climbed, "shaft did not use a ladder")
	_check(pending >= 7, "threshold skipped")
	_check(lift >= Passage.OPEN - 1, "gate did not lift")
	var entry: Passage = stage.passage
	_check(entry.incoming == ROUTE[z] and entry.spawn == Map.ZONES[z+1][2], "mismatched entrance")
	_check(entry.locked == (z == 4), "wrong lock on entry")
	_check(stage.gate_ticks == 0 and entry.arrival == Passage.PAN, "wrong arrival clock")
	var start: float = stage.camera.offset.x
	var sliding := not z in [8,9,11]
	if sliding:
		_check(start < 0 and absf(stage.player.position.x - start - scroll) <= 4, "horizontal discontinuity")
	else:
		_check(start == 0, "horizontal pan at shaft or turn")
	var last := start
	for t in Passage.PAN:
		await physics_frame
		var dx: float = stage.camera.offset.x - last
		_check(dx >= 0 and dx <= 18, "camera reversal or jump")
		last = stage.camera.offset.x
		trace = (trace*31 + roundi(last) + 256) % 1000000007
	_check(stage.zone == z+1 and entry.arrival == 0 and last == 0, "arrival did not settle")
	print("LINK Z%02d -> Z%02d type=%s pan=%.0f" % [z+1,z+2,Kind.keys()[ROUTE[z]],start])

func _cancel() -> void:
	stage._enter(4)
	for i in 3: await physics_frame
	var p: FeelPlayer = stage.player
	var door: Passage = stage.passage
	p.position = door.goal - Vector2(40,15)
	for i in 10: await physics_frame
	_check(door.opening == Passage.OPEN and stage.gate_ticks == 0, "approach should only open")
	p.position = door.goal - Vector2(0,15)
	for i in 4: await physics_frame
	_check(stage.gate_ticks == 4, "did not arm")
	p.position = Vector2(100,129)
	for i in 10: await physics_frame
	_check(stage.zone == 4 and stage.gate_ticks == 0 and door.opening == 0, "retreat did not close")
	p.position = door.goal - Vector2(0,15)
	for i in 5: await physics_frame
	p.kill()
	await physics_frame
	_check(stage.gate_ticks == 0 and stage.zone == 4, "death left an armed exit")
	var stale: int = stage.world.get_instance_id()
	stage._enter(4)
	stage._cross(stale)
	_check(stage.zone == 4 and stage.camera.offset == Vector2.ZERO, "obsolete passage switched room")
	stage._enter(6,202.0)
	for i in 3: await physics_frame
	Input.action_press("reset_lab")
	await physics_frame
	Input.action_release("reset_lab")
	for i in 4: await physics_frame
	_check(stage.zone == 6 and stage.passage.arrival == 0 and stage.camera.offset == Vector2.ZERO, "retry carried camera offset")

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_passage_test.json"
	if not Map.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await physics_frame
	stage = current_scene
	_check(Passage.LINKS.size() == Map.ZONES.size()-1, "unpaired boundary")
	_check(stage.passage.incoming == -1, "entrance before first room")
	for z in ROUTE.size(): await _crossing(z)
	_check(stage.passage.outgoing == -1 and not stage.clear, "boss bypass")
	await _cancel()
	print("PASSAGE RESULT checks=%d failures=%d trace=%d" % [checks,failures,trace])
	quit(1 if failures else 0)
