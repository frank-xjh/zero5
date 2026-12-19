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
	var heavy := z in [3,4,5,6,12,13]
	var climbed := false
	var opening_frames := 0
	var pending := 0
	var scroll := 0.0
	for i in 110:
		await physics_frame
		if stage.world != old: break
		climbed = climbed or p.ladder != null
		if door.opening > 0:
			opening_frames += 1
			_check(heavy and door.opening == opening_frames, "motion skipped or repeated")
			_check(p.door_2d and p.interaction_locked and p.velocity == Vector2.ZERO, "door input lock")
			trace = (trace*31 + door.art.tracks[2][door.opening-1]) % 1000000007
		pending = maxi(pending, stage.gate_ticks)
		scroll = p.position.x - stage.camera.get_screen_center_position().x + 120
	for a in ["jump","move_up","move_down"]: Input.action_release(a)
	_check(stage.zone == z+1 and not is_instance_valid(old), "did not advance once")
	if stage.zone != z+1: return
	if z in [8,11]: _check(climbed, "shaft did not use a ladder")
	_check(pending >= 7, "threshold skipped")
	_check(opening_frames == (68 if heavy else 0), "wrong opening duration")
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
		_check(stage.player.door_2d == (heavy and t+1 < Passage.PAN), "wrong control handoff")
		var dx: float = stage.camera.offset.x - last
		_check(dx >= 0 and dx <= 18, "camera reversal or jump")
		last = stage.camera.offset.x
		trace = (trace*31 + roundi(last) + 256) % 1000000007
	_check(stage.zone == z+1 and entry.arrival == 0 and last == 0, "arrival did not settle")
	_check(entry.closing == (74 if heavy else 0), "wrong closing track")
	for tick in entry.closing:
		_check(entry.closing == 74-tick, "closing timer")
		trace = (trace*31 + entry.art.tracks[3][tick]) % 1000000007
		await physics_frame
	_check(entry.closing == 0 and not stage.player.interaction_locked, "entry did not close")
	print("LINK Z%02d -> Z%02d type=%s pan=%.0f" % [z+1,z+2,Kind.keys()[ROUTE[z]],start])

func _cancel() -> void:
	stage._enter(4)
	for i in 3: await physics_frame
	var p: FeelPlayer = stage.player
	var door: Passage = stage.passage
	p.position = door.goal - Vector2(40,15)
	for i in 10: await physics_frame
	_check(door.opening == 0 and stage.gate_ticks == 0, "proximity opened a 2D door")
	p.position = Vector2(100,129)
	for i in 10: await physics_frame
	_check(stage.zone == 4 and stage.gate_ticks == 0 and door.opening == 0, "retreat triggered door")
	p.position = door.goal - Vector2(8,15)
	p._start_dash()
	p._capture_afterimage()
	p._start_saber_attack()
	_check(p.afterimage_count() > 0 and not p.attack_data.is_empty(), "dash attack setup")
	var start := p.position
	for action in ["move_left","jump","dash","main_attack"]: Input.action_press(action)
	for i in 5: await physics_frame
	for action in ["move_left","jump","dash","main_attack"]: Input.action_release(action)
	_check(stage.gate_ticks == 5 and p.door_2d and p.state == "run", "ground passage not armed")
	_check(p.position == start and p.velocity == Vector2.ZERO and p._body_shape.size == Vector2(15,30), "door posture")
	_check(p.afterimage_count() == 0 and p.attack_data.is_empty() and p.dash_ticks == 0 and not p.buster_pending, "attack or dash survived")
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

func _airborne() -> void:
	stage._enter(4)
	for i in 4: await physics_frame
	var p: FeelPlayer = stage.player
	p.position = Vector2(150,129)
	Input.action_press("jump")
	for i in 5: await physics_frame
	Input.action_release("jump")
	_check(not p.is_on_floor(), "air setup")
	p.position = Vector2(198,105)
	await physics_frame
	_check(p.state == "fall" and p.door_airborne and p.velocity == Vector2.ZERO, "airborne entry")
	for i in 68: await physics_frame
	_check(stage.zone == 5 and stage.player.door_airborne and stage.player.position.y == 105, "height lost")
	for i in Passage.PAN: await physics_frame
	_check(not stage.player.door_2d and stage.player.velocity.y > 0 and stage.player.state == "fall", "fall did not resume")
	Input.action_press("move_right")
	for i in 8: await physics_frame
	Input.action_release("move_right")
	_check(stage.player.position.x > 40, "controls stayed locked")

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
	await _airborne()
	print("PASSAGE RESULT checks=%d failures=%d trace=%d" % [checks,failures,trace])
	quit(1 if failures else 0)
