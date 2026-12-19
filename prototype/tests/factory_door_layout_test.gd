extends SceneTree

# ART03: every drawn door frame stays inside its jamb, header and floor line,
# entry mirrors exit, and the drawn timeline is the source track tick by tick.
const Map := preload("res://scripts/runtime/factory_map.gd")
const Passage := preload("res://scripts/runtime/factory_passage.gd")
const Door := preload("res://scripts/runtime/factory_door_frames.gd")
const DOORS := [3, 4, 5, 6, 12, 13]
const HEIGHT := 64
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

# World pixels a record draws, using the same rows and mirror as the record.
func _world(record: Dictionary, rows: Vector2i) -> Array:
	var out := []
	var pivot: Vector2i = record.pivot
	for at: Vector2i in pixels[record.frame]:
		if at.y < rows.x or at.y >= rows.y: continue
		var x := pivot.x - at.x - 1 if record.mirror else pivot.x + at.x
		out.append(Vector2i(x, pivot.y + at.y))
	return out

# Returns the list of broken rules; empty means the frame is laid out correctly.
func _faults(record: Dictionary, rows: Vector2i) -> Array:
	var faults := []
	var top: int = record.top
	var floor_y: int = record.floor
	var center: int = record.center
	var post: int = record.post
	if rows != Vector2i(top-floor_y, 0): faults.append("leaf rows differ from the opening")
	for at: Vector2i in _world(record, rows):
		if at.y < top or at.y >= floor_y:
			faults.append("leaf outside frame at %s" % at)
			break
		if at.y < top+5 and (at.x < center-16 or at.x >= center+17):
			faults.append("leaf beside header at %s" % at)
			break
		if (record.side > 0 and at.x < post-3) or (record.side < 0 and at.x > post+3):
			faults.append("leaf crosses jamb at %s" % at)
			break
	var edge: int = record.room_edge
	if edge < post-3 or edge > post+4: faults.append("corridor passes jamb (%d, post %d)" % [edge, post])
	return faults

func _verify(record: Dictionary, expected: int, label: String) -> void:
	drawn_frames += 1
	_check(record.frame == expected, "%s drew frame %d, track says %d" % [label, record.frame, expected])
	for fault in _faults(record, record.rows):
		_check(false, "%s frame %d: %s" % [label, record.frame, fault])
	checks += 1
	trace = (trace*31 + record.frame*977 + record.pivot.x*7 + record.top) % 1000000007

func _span(record: Dictionary) -> Vector2i:
	var low := 1 << 20
	var high := -(1 << 20)
	for at: Vector2i in _world(record, record.rows):
		low = mini(low, at.x)
		high = maxi(high, at.x)
	return Vector2i(low, high)

# Static layout of one frame at an imaginary jamb, both ends.
func _static_pair(frame: int) -> Array:
	var pair := []
	for entry in [false, true]:
		var side := -1 if entry else 1
		var center := 100
		pair.append({"frame": frame, "pivot": Vector2i(Passage.leaf_pivot_x(center, entry), 120),
				"mirror": entry, "rows": Passage.leaf_rows(HEIGHT), "center": center,
				"top": 120-HEIGHT, "floor": 120, "post": center - side*13, "side": side,
				"room_edge": Passage.room_edge(center, side)})
	return pair

func _static() -> void:
	for frame in art.frames.size():
		var pair := _static_pair(frame)
		for record in pair: _check(_faults(record, record.rows).is_empty(), "static frame %d" % frame)
		var out := _span(pair[0])
		var back := _span(pair[1])
		# A fully retracted leaf has no rows left in the opening at either end.
		_check((out.x > out.y and back.x > back.y) or (out.x - 100 == 100 - back.y - 1 and out.y - 100 == 100 - back.x - 1),
				"frame %d entry is not the mirror of exit" % frame)
	# Counter-examples: the rules must reject the layouts ART03 replaced.
	var bad := 0
	var expected := 0
	for frame in art.frames.size():
		var pair := _static_pair(frame)
		# Full canvas: caps reached 12 px above the header and into the floor.
		if not _faults(pair[0], Vector2i(-Door.PIVOT.y, Door.SIZE.y-Door.PIVOT.y)).is_empty(): bad += 1
		# Corridor box stopping 16 px past the entry jamb.
		var wide: Dictionary = pair[1].duplicate()
		wide.room_edge = wide.center + 31
		if not _faults(wide, wide.rows).is_empty(): bad += 1
		# Entry pivot without the mirror.
		# Only frames with leaf rows in the opening can show a wrong mirror.
		var flat: Dictionary = pair[1].duplicate()
		flat.mirror = false
		if not _faults(flat, flat.rows).is_empty(): bad += 1
		expected += 3 if not _world(flat, flat.rows).is_empty() else 2
	_check(bad == expected and expected > art.frames.size()*2,
			"counter-examples: %d of %d rejected" % [bad, expected])

# Every tick is drawn when rendering runs at least as often as physics. At a
# lower render rate (30 fps runs two ticks per frame) only the cover shrinks.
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
	var old = stage.world
	var door: Passage = stage.passage
	var p: FeelPlayer = stage.player
	_check(p.get_parent() == door.get_parent() and p.get_index() > door.get_index() and p.z_index >= door.z_index,
			"player not drawn over the passage")
	await process_frame
	_check(door.drawn.has(false) and door.drawn[false].frame == art.tracks[0][0], "closed exit not drawn")
	_verify(door.drawn[false], art.tracks[0][0], "exit idle")
	p.position = door.goal - Vector2(0,15)
	var seen := 0
	var physics0 := Engine.get_physics_frames()
	var frames0 := Engine.get_process_frames()
	for i in 110:
		await physics_frame
		if stage.world != old: break
		await process_frame
		if stage.world != old: break
		if door.opening > 0:
			seen += 1
			_verify(door.drawn[false], art.tracks[Door.OPEN][door.opening-1], "exit open %d" % door.opening)
	_covered(seen, art.tracks[Door.OPEN].size(), Engine.get_physics_frames()-physics0,
			Engine.get_process_frames()-frames0, "opening")
	_check(stage.zone == z+1, "did not advance")
	if stage.zone != z+1: return
	var entry: Passage = stage.passage
	var closing_seen := 0
	physics0 = Engine.get_physics_frames()
	frames0 = Engine.get_process_frames()
	for i in Passage.PAN + art.tracks[Door.CLOSE].size() + 4:
		await process_frame
		_check(entry.drawn.has(true), "entry door not drawn")
		if not entry.drawn.has(true): return
		var expected: int = art.tracks[1][0]
		if entry.arrival == 0 and entry.closing > 0:
			expected = art.tracks[Door.CLOSE][art.tracks[Door.CLOSE].size()-entry.closing]
			closing_seen += 1
		elif entry.arrival == 0:
			expected = art.tracks[0][0]
		_verify(entry.drawn[true], expected, "entry a=%d c=%d" % [entry.arrival, entry.closing])
		await physics_frame
	_covered(closing_seen, art.tracks[Door.CLOSE].size(), Engine.get_physics_frames()-physics0,
			Engine.get_process_frames()-frames0, "closing")
	_check(entry.closing == 0 and entry.drawn[true].frame == art.tracks[0][0], "entry door left open")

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
