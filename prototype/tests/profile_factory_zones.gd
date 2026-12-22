extends SceneTree

# What entering a factory zone costs: scene load from the title, the first
# entry of each zone by walking on, and retries. Zones cache tiles and sprites
# once used, so one process gives one first-entry sample per zone;
# tools/profile_factory_zones.py runs many processes and sums them up.
# Run with --fixed-fps 60 --disable-vsync: one physics tick and one rendered
# frame per iteration, uncapped, so the wall interval is the full frame cost.
const SETTLE := 16
const LIMIT := 600
const BASELINE := 12 # Plain frames before a switch, for comparison.
const AFTER := 3 # Frames after a switch that are searched for a second stall.

var stage: Node2D
var retries := 4
var headless := false
var last := 0
var seen := 0
var leaving := false
var tail := {}
var tail_frames := 0
var recent := PackedFloat64Array()
var report := {"load": {}, "first": [], "retry": [], "door_end": []}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.get_node("SessionService").save_path = "user://profile_factory_zones.json"
	var args := OS.get_cmdline_user_args()
	var option := args[1].split("=") if args.size() == 2 else PackedStringArray(["retries", "4"])
	if args.is_empty() or args.size() > 2 or args[0].contains("=") or option.size() != 2 or option[0] != "retries" or not option[1].is_valid_int() or int(option[1]) < 1:
		printerr("ZONE PROFILE expected output.json [retries=N] with a positive integer")
		quit(2)
		return
	retries = int(option[1])
	headless = DisplayServer.get_name() == "headless"
	Engine.max_fps = 0
	change_scene_to_file("res://scenes/initial_menu.tscn")
	await scene_changed
	for i in SETTLE: await physics_frame
	await _load_stage()
	for zone in 15:
		if zone > 0 and not await _advance():
			printerr("ZONE PROFILE stuck in zone %d" % zone)
			quit(1)
			return
		if not await _retry_zone():
			printerr("ZONE PROFILE retry failed in zone %d" % (zone + 1))
			quit(1)
			return
	report["boss_art_ms"] = _boss_art()
	report["meta"] = {"godot": Engine.get_version_info()["string"], "rendering_method": RenderingServer.get_current_rendering_method(),
		"display_driver": DisplayServer.get_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(), "cpu_count": OS.get_processor_count(), "window": [root.size.x, root.size.y], "retries": retries}
	root.get_node("SoundService").quit_game(0 if _write(args[0]) else 1)

# change_scene_to_file does the same steps; here each one is timed, and the
# stage gets its stopwatch before it enters the tree.
func _load_stage() -> void:
	var start := Time.get_ticks_usec()
	var packed: PackedScene = load("res://scenes/repair_lab.tscn")
	var loaded := Time.get_ticks_usec()
	var timed: Script = load("res://tests/profile_factory_stage.gd")
	var ready := Time.get_ticks_usec()
	stage = packed.instantiate()
	# Swapping the script drops the nodes its variables had made.
	for node: Node in [stage.hud, stage.gauges, stage.music]: node.free()
	stage.set_script(timed)
	current_scene.free()
	root.add_child(stage)
	current_scene = stage
	var added := Time.get_ticks_usec()
	report["load"] = {"resources_ms": (loaded - start) / 1000.0, "scene_ms": (added - ready) / 1000.0}
	last = added
	if headless: process_frame.connect(_frame)
	else: RenderingServer.frame_post_draw.connect(_frame)
	for i in SETTLE: await physics_frame

# Runs once per rendered frame. A zone entered since the last call belongs to
# the frame that just ended.
func _frame() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	var held: bool = stage.old_world != null
	var plain := true
	if stage.entries.size() > seen:
		var entry: Dictionary = stage.entries.back()
		entry["frame_ms"] = ms
		entry["usual_ms"] = _median(recent)
		entry["after_ms"] = 0.0
		tail = entry
		tail_frames = AFTER
		if seen == 0:
			# The load happened outside this frame; add it back.
			report["load"]["first_frame_ms"] = ms
			report["load"]["enter"] = entry
		else:
			report["retry" if entry["zone"] == stage.entries[seen - 1]["zone"] else "first"].append(entry)
		seen = stage.entries.size()
		plain = false
	elif leaving and not held:
		report["door_end"].append({"zone": stage.zone + 1, "frame_ms": ms, "usual_ms": _median(recent)})
		plain = false
	elif tail_frames > 0:
		tail["after_ms"] = maxf(tail["after_ms"], ms)
		tail_frames -= 1
	leaving = held
	if plain:
		recent.append(ms)
		if recent.size() > BASELINE: recent.remove_at(0)

# Walk out of the zone as a player would, from just before its exit.
func _advance() -> bool:
	var zone: int = stage.zone
	var passage: Node = stage.passage
	var player: FeelPlayer = stage.player
	if passage.locked or stage._locked():
		for enemy in get_nodes_in_group("enemy"): enemy.force_defeat()
		for i in SETTLE: await physics_frame
	var keys: Array[StringName] = []
	if passage.is_door(passage.outgoing):
		player.position = Vector2(passage.touch_x() - 12, passage.goal.y - 15)
		keys = [&"move_right"]
	elif zone == 11:
		player.position = Vector2(200, 97)
		keys = [&"jump", &"move_up"]
	else:
		player.position = passage.goal - Vector2(0, 15)
		if zone == 8: keys = [&"move_down"]
	for key in keys: Input.action_press(key)
	for i in LIMIT:
		await physics_frame
		if stage.zone != zone or stage.door_phase != stage.Door2D.NONE: break
	for key in keys: Input.action_release(key)
	for i in LIMIT:
		if stage.zone == zone + 1 and stage.door_phase == stage.Door2D.NONE: break
		await physics_frame
	for i in SETTLE: await physics_frame
	return stage.zone == zone + 1

func _retry_zone() -> bool:
	for round in retries:
		var before: int = stage.retries
		Input.action_press(&"reset_lab")
		for i in LIMIT:
			await physics_frame
			if stage.retries > before: break
		Input.action_release(&"reset_lab")
		for i in SETTLE: await physics_frame
		if stage.retries != before + 1: return false
	return true

# The boss sprites are built inside the first entry of zone 15. Build them once
# more from scratch to see their share.
func _boss_art() -> float:
	var frames: Script = load("res://scripts/runtime/hellbat_frames.gd")
	var none: Array[Texture2D] = []
	frames._cached_frames = none
	frames._cached_sequences = []
	var start := Time.get_ticks_usec()
	frames.new().read()
	return (Time.get_ticks_usec() - start) / 1000.0

func _median(values: PackedFloat64Array) -> float:
	if values.is_empty(): return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[(sorted.size() - 1) / 2]

func _write(output: String) -> bool:
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		printerr("ZONE PROFILE cannot open %s (%s)" % [output, error_string(FileAccess.get_open_error())])
		return false
	var written := file.store_string(JSON.stringify(report))
	file.flush()
	var ok := written and file.get_error() == OK
	file.close()
	if not ok: printerr("ZONE PROFILE cannot write " + output)
	return ok
