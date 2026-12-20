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
const DOORS := [3,4,5,6,12,13]
const Phase := preload("res://scripts/repair_lab.gd").Door2D

# One door per seam: touch pauses the room, the leaf opens for 68 ticks, the
# camera scrolls into the next map while the player walks to its spawn, the
# leaf closes for 74 ticks, then control returns.
func _door_crossing(z: int) -> void:
	stage._enter(z)
	for i in 4: await physics_frame
	var a_world: Node2D = stage.world
	var door: Passage = stage.passage
	var p: FeelPlayer = stage.player
	_check(door.outgoing == ROUTE[z] and door.exit_seam() == Vector2(stage.map.size.x, Map.ZONES[z][3].y), "door not on the seam")
	if z == 5:
		p.position = Vector2(door.touch_x() - 4, door.goal.y - 15)
		Input.action_press("move_right")
		for i in 12: await physics_frame
		Input.action_release("move_right")
		_check(door.locked and stage.door_phase == Phase.NONE and door.opening == 0, "guard bypass")
		get_first_node_in_group("enemy").force_defeat()
		for i in 4: await physics_frame
	p.position = Vector2(door.touch_x() - 12, door.goal.y - 15)
	Input.action_press("move_right")
	var waited := 0
	while stage.door_phase == Phase.NONE and waited < 60:
		await physics_frame
		waited += 1
	Input.action_release("move_right")
	_check(stage.door_phase == Phase.OPEN and door.opening == 1, "touch did not open the door")
	_check(p.position.x >= door.touch_x() and a_world.process_mode == Node.PROCESS_MODE_DISABLED, "room not paused at touch")
	var held := p.position
	var gait := p.run_gait_tick
	var opened := 1
	trace = (trace*31 + door.art.tracks[2][0]) % 1000000007
	# The scroll starts right after the frame that shows the 68th pose.
	while stage.zone == z and opened < 80:
		await physics_frame
		opened += 1
		_check(door.opening == opened, "motion skipped or repeated")
		var active: FeelPlayer = stage.player
		_check(active.global_position == a_world.position + held and active.run_gait_tick == gait and active.velocity == Vector2.ZERO, "player moved while paused")
		# The room shows its own half of the wall and the door, never the next map.
		if stage.zone == z: _check(_view_right(stage) <= door.width, "view passes the seam while opening")
		trace = (trace*31 + door.art.tracks[2][door.opening-1]) % 1000000007
	_check(opened == 68, "wrong opening duration %d" % opened)
	_check(stage.zone == z+1 and stage.door_phase == Phase.SCROLL, "did not scroll into the next map")
	if stage.zone != z+1: return
	var entry: Passage = stage.passage
	var b: FeelPlayer = stage.player
	_check(stage.old_world == a_world and is_instance_valid(a_world), "left map not kept beside the seam")
	_check(not is_instance_valid(p) and get_nodes_in_group("player") == [b], "old player still registered during scroll")
	_check(a_world.position + door.exit_seam() == entry.entry_seam(), "the two maps do not share one seam")
	_check(not door.show_exit and entry.entry_open and entry.incoming == ROUTE[z], "more than one door at the seam")
	_check(stage.world.process_mode == Node.PROCESS_MODE_DISABLED and b.door_2d and b.door_walk, "next map not paused")
	_check(b.position == held + a_world.position and b.run_gait_tick == gait, "player jumped at the seam")
	var cam_last: Vector2 = stage.camera.position
	var x_last := b.position.x
	var scrolled := 0
	while stage.door_phase == Phase.SCROLL and scrolled < 200:
		await physics_frame
		scrolled += 1
		var cam: Vector2 = stage.camera.position
		_check(cam.x >= cam_last.x and cam.x - cam_last.x <= stage.SCROLL_SPEED + 1, "camera reversal or jump %s -> %s at %d" % [cam_last, cam, scrolled])
		_check(b.position.x >= x_last, "player walked back")
		cam_last = cam
		x_last = b.position.x
		trace = (trace*31 + roundi(cam.x) + 256) % 1000000007
	_check(scrolled == stage.scroll_ticks and b.position.x == Map.ZONES[z+1][2].x, "player did not reach the spawn")
	_check(cam_last == stage._camera_target(b.position), "camera did not settle on the next map")
	_check(entry.closing == 74 and not entry.entry_open and not b.door_walk, "wrong closing track")
	for tick in 74:
		_check(entry.closing == 74-tick and stage.door_phase == Phase.CLOSE and b.interaction_locked, "closing timer")
		_check(_view_left(stage) >= 0, "view passes the seam while closing")
		trace = (trace*31 + entry.art.tracks[3][tick]) % 1000000007
		await physics_frame
	_check(stage.door_phase == Phase.NONE and entry.closing == 0 and not b.door_2d, "entry did not close")
	await process_frame
	_check(not is_instance_valid(a_world) and stage.old_world == null, "left map not freed")
	_check(stage.world.process_mode == Node.PROCESS_MODE_INHERIT and stage.camera.limit_left == 0 and stage.camera.limit_right == (336 if stage.boss else entry.width), "room not resumed")
	Input.action_press("move_right")
	for i in 8: await physics_frame
	Input.action_release("move_right")
	_check(b.position.x > Map.ZONES[z+1][2].x, "controls stayed locked")
	print("LINK Z%02d -> Z%02d type=%s scroll=%d" % [z+1,z+2,Kind.keys()[ROUTE[z]],scrolled])

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Z%02d gate=%d %s" % [stage.zone+1,stage.gate_ticks,message])

func _crossing(z: int) -> void:
	if z in DOORS:
		await _door_crossing(z)
		return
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
	var heavy := false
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
	_check(door.opening == 0 and stage.door_phase == Phase.NONE, "proximity opened a 2D door")
	p.position = Vector2(100,129)
	for i in 10: await physics_frame
	_check(stage.zone == 4 and door.opening == 0, "retreat triggered door")
	p.position = Vector2(door.touch_x(), 129)
	p._start_dash()
	p._capture_afterimage()
	p._start_saber_attack()
	_check(p.afterimage_count() > 0 and not p.attack_data.is_empty(), "dash attack setup")
	var start := p.position
	for action in ["move_left","jump","dash","main_attack"]: Input.action_press(action)
	for i in 5: await physics_frame
	for action in ["move_left","jump","dash","main_attack"]: Input.action_release(action)
	_check(stage.door_phase == Phase.OPEN and p.door_2d and p.state == "run", "ground passage not armed")
	_check(p.position == start and p.velocity == Vector2.ZERO and p._body_shape.size == Vector2(15,30), "door posture")
	_check(p.afterimage_count() == 0 and p.attack_data.is_empty() and p.dash_ticks == 0 and not p.buster_pending, "attack or dash survived")
	# Retry while the leaf opens stays in this room.
	await _press_retry()
	_check(stage.zone == 4 and stage.door_phase == Phase.NONE and stage.passage.opening == 0, "retry while opening left the room")
	_check(stage.world.process_mode == Node.PROCESS_MODE_INHERIT and not stage.player.door_2d, "retry left the room paused")
	# Retry while scrolling or closing restarts the next room and frees the first.
	for phase in [Phase.SCROLL, Phase.CLOSE]:
		stage._enter(4)
		for i in 3: await physics_frame
		stage.player.position = Vector2(stage.passage.touch_x(), 129)
		var guard := 0
		while stage.door_phase != phase and guard < 300:
			await physics_frame
			guard += 1
		var left: Node2D = stage.old_world
		_check(stage.zone == 5 and is_instance_valid(left), "phase %d not reached" % phase)
		await _press_retry()
		_check(stage.zone == 5 and stage.door_phase == Phase.NONE and stage.old_world == null and not is_instance_valid(left), "retry kept the left map")
		_check(stage.camera.limit_left == 0 and stage.camera.limit_top == 0 and not stage.player.door_2d, "retry kept the crossing")
	var stale: int = stage.world.get_instance_id()
	stage._enter(4)
	stage._scroll(stale)
	stage._cross(stale)
	_check(stage.zone == 4 and stage.camera.offset == Vector2.ZERO, "obsolete passage switched room")
	stage._enter(1,202.0)
	for i in 3: await physics_frame
	await _press_retry()
	_check(stage.zone == 1 and stage.passage.arrival == 0 and stage.camera.offset == Vector2.ZERO, "retry carried camera offset")

func _press_retry() -> void:
	var before: int = stage.retries
	var phase: int = stage.door_phase
	Input.action_press("reset_lab")
	await physics_frame
	Input.action_release("reset_lab")
	for i in 4: await physics_frame

	_check(stage.retries == before + 1, "phase %d counted %d retries for one R" % [phase,stage.retries-before])
	_check(get_nodes_in_group("player") == [stage.player], "retry left multiple players")

func _airborne() -> void:
	stage._enter(4)
	for i in 4: await physics_frame
	var p: FeelPlayer = stage.player
	var door: Passage = stage.passage
	p.position = Vector2(150,129)
	Input.action_press("jump")
	for i in 5: await physics_frame
	Input.action_release("jump")
	_check(not p.is_on_floor(), "air setup")
	p.position = Vector2(door.touch_x(),105)
	await physics_frame
	_check(stage.door_phase == Phase.OPEN and p.state == "fall" and p.door_airborne and p.velocity == Vector2.ZERO, "airborne entry")
	var y := p.position.y
	while stage.door_phase != Phase.CLOSE: await physics_frame
	_check(stage.zone == 5 and stage.player.door_airborne and stage.player.position.y == y, "height lost")
	while stage.door_phase != Phase.NONE: await physics_frame
	await physics_frame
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

# Edges of the view the camera actually shows, limits applied.
func _view_left(stage) -> float:
	return stage.camera.get_screen_center_position().x - 120

func _view_right(stage) -> float:
	return stage.camera.get_screen_center_position().x + 120
