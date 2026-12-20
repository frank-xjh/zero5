extends SceneTree

# One door per seam. The exit of one map and the entry of the next are the same
# door: its pivot sits on the seam at the shared floor line, the exported left
# half is drawn with its mirror, and the shut door fills the 32 px wall column.
# Both maps draw it there, and only one of them draws it at a time. Every drawn pose
# follows the source track tick by tick.
const Map := preload("res://scripts/runtime/factory_map.gd")
const Passage := preload("res://scripts/runtime/factory_passage.gd")
const Door := preload("res://scripts/runtime/factory_door_frames.gd")
const Phase := preload("res://scripts/repair_lab.gd").Door2D
const DOORS := [3, 4, 5, 6, 12, 13]
var stage: Node
var art: Door
var checks := 0
var failures := 0
var drawn_frames := 0
var trace := 0
# Opaque pixels of each composed frame, relative to the pivot.
var pixels: Array = []

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Z%02d %s" % [stage.zone+1 if stage else 0, message])

func _opaque(frame: int) -> Array:
	var img: Image = art.frames[frame].get_image()
	var out := []
	for v in img.get_height():
		for u in img.get_width():
			if img.get_pixel(u,v).a > 0.0:
				out.append(Vector2i(u,v) - Door.PIVOT)
	return out

# Returns the broken rules for a leaf drawn with this pivot at this seam.
func _faults(frame: int, pivot: Vector2i, seam: Vector2i, halves := 2, mirrored := false) -> Array:
	var faults := []
	if pivot != seam: faults.append("pivot %s off seam %s" % [pivot, seam])
	var low := 1 << 20
	var high := -(1 << 20)
	for at: Vector2i in pixels[frame]:
		# Inspect the actual composed frame. Do not manufacture a missing
		# mirror in the test. Crop only for the broken-layout counterexamples.
		if halves == 1 and at.x >= 0: continue
		var x := pivot.x - at.x - 1 if mirrored else pivot.x + at.x
		low = mini(low, x)
		high = maxi(high, x)
	if high < low: return ["empty pose"]
	# A whole door is symmetric about the seam.
	if low + high != 2*seam.x - 1: faults.append("door not centred on the seam (%d..%d)" % [low, high])
	# The shut door spans the full 32 px wall column, half in each map.
	if frame == art.tracks[0][0] and (low != seam.x - Passage.HOUSING or high != seam.x + Passage.HOUSING - 1):
		faults.append("shut door does not fill the wall column (%d..%d)" % [low, high])
	return faults

func _verify(record: Dictionary, expected: int, seam: Vector2i, label: String) -> void:
	drawn_frames += 1
	_check(record.frame == expected, "%s drew frame %d, track says %d" % [label, record.frame, expected])
	_check(record.seam == seam, "%s drawn at seam %s, expected %s" % [label, record.seam, seam])
	_check(record.texture == stage.door_art.frames[expected], "%s drew the wrong texture" % label)
	for fault in _faults(record.frame, record.pivot, seam):
		_check(false, "%s frame %d: %s" % [label, record.frame, fault])
	trace = (trace*31 + record.frame*977 + record.pivot.x*7 + record.pivot.y) % 1000000007

func _static() -> void:
	var seam := Vector2i(240, 144)
	for frame in art.frames.size():
		_check(_faults(frame, seam, seam).is_empty(), "static frame %d" % frame)
	# The two asymmetric poses contain a bar across the center line.
	# Verify that those tiles retain their source orientation.
	for frame in [5,7]:
		var img := art.frames[frame].get_image()
		var reflected := img.duplicate() as Image
		reflected.flip_x()
		_check(img.get_data() != reflected.get_data(), "center bar was mirrored twice")
	# Counter-examples: the rules must reject the layouts this replaced.
	var bad := 0
	var shut: int = art.tracks[0][0]
	# The former exit leaf stood 38 px inside the room, beside a drawn frame.
	if not _faults(shut, Vector2i(202+16, 144), seam, 1).is_empty(): bad += 1
	# The former entry leaf was a second, mirrored copy 32 px left of the spawn.
	if not _faults(shut, Vector2i(40-32, 144), Vector2i(0, 144), 1, true).is_empty(): bad += 1
	# A door lifted off the shared floor line.
	if not _faults(shut, seam + Vector2i(0,-12), seam).is_empty(): bad += 1
	# Only the exported half, 8 px past the seam (commits 3f48285 and 32f2ff6).
	if not _faults(shut, seam, seam, 1).is_empty(): bad += 1
	var half_open := 0
	for frame in art.frames.size():
		if not _faults(frame, seam, seam, 1).is_empty(): half_open += 1
	_check(bad == 4 and half_open == art.frames.size(), "counter-examples: %d of 4, half door rejected in %d of %d frames" % [bad, half_open, art.frames.size()])
	# The hall corridor still stops inside its jamb on both sides.
	for side in [1, -1]:
		var post: int = 100 - side*13
		var edge := Passage.room_edge(100, side)
		_check(edge >= post-3 and edge <= post+4, "corridor passes jamb on side %d" % side)

# At a lower render rate than physics only some ticks are drawn.
func _covered(seen: int, total: int, physics: int, frames: int, label: String) -> void:
	var step := maxi(1, ceili(float(physics) / maxf(1.0, float(frames))))
	if step == 1:
		_check(seen == total, "%s drew %d of %d ticks" % [label, seen, total])
	else:
		_check(seen * step >= total - step and seen < total, "%s drew %d of %d ticks at step %d" % [label, seen, total, step])

func _crossing(z: int) -> void:
	stage._enter(z)
	for i in 4: await physics_frame
	for guard in get_nodes_in_group("enemy"): guard.force_defeat()
	for i in 20: await physics_frame
	var left: Node2D = stage.world
	var door: Passage = stage.passage
	var p: FeelPlayer = stage.player
	var exit_seam := Vector2i(door.exit_seam())
	await process_frame
	_verify(door.drawn[false], art.tracks[0][0], exit_seam, "exit idle")
	p.position = Vector2(door.touch_x(), door.goal.y - 15)
	var seen := 0
	var physics0 := Engine.get_physics_frames()
	var frames0 := Engine.get_process_frames()
	var last := 0
	while stage.zone == z and seen < 200:
		await physics_frame
		await process_frame
		if door.opening == 0 or door.opening == last: continue
		last = door.opening
		seen += 1
		_verify(door.drawn[false], art.tracks[Door.OPEN][door.opening-1], exit_seam, "exit open %d" % door.opening)
	_covered(seen, art.tracks[Door.OPEN].size(), Engine.get_physics_frames()-physics0,
			Engine.get_process_frames()-frames0, "opening")
	_check(stage.zone == z+1, "did not advance")
	if stage.zone != z+1: return
	var entry: Passage = stage.passage
	var entry_seam := Vector2i(entry.entry_seam())
	_check(Vector2i(left.position) + exit_seam == entry_seam, "maps do not meet at the seam")
	var closing_seen := 0
	physics0 = Engine.get_physics_frames()
	frames0 = Engine.get_process_frames()
	var guard := 0
	# Physics runs before the frame is drawn, so read the phase after drawing.
	while guard < 400:
		guard += 1
		if is_instance_valid(door): door.drawn.erase(false)
		await process_frame
		_check(not is_instance_valid(door) or not door.drawn.has(false), "left map drew a second door")
		var expected: int = art.tracks[1][0]
		if stage.door_phase == Phase.CLOSE:
			expected = art.tracks[Door.CLOSE][art.tracks[Door.CLOSE].size()-entry.closing]
			closing_seen += 1
		elif stage.door_phase == Phase.NONE:
			expected = art.tracks[0][0]
		_verify(entry.drawn[true], expected, entry_seam, "entry %d" % stage.door_phase)
		if stage.door_phase == Phase.NONE: break
		await physics_frame
	_covered(closing_seen, art.tracks[Door.CLOSE].size(), Engine.get_physics_frames()-physics0,
			Engine.get_process_frames()-frames0, "closing")
	await process_frame
	_check(entry.drawn[true].frame == art.tracks[0][0], "entry door left open")

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_door_layout_test.json"
	if not Map.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	art = Door.new()
	if not art.read():
		push_error("Door frames failed to load")
		quit(1)
		return
	for frame in art.frames.size(): pixels.append(_opaque(frame))
	_static()
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await physics_frame
	stage = current_scene
	for z in DOORS: await _crossing(z)
	print("DOOR LAYOUT RESULT checks=%d failures=%d frames=%d trace=%d" % [checks,failures,drawn_frames,trace])
	quit(1 if failures else 0)
