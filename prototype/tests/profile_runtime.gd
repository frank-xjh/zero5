extends SceneTree

var stage: Node2D
var phase_tick := 0
var active := false
var samples: Array[float] = []
var cpu_samples: Array[float] = []
var physics_samples: Array[float] = []
var draw_samples: Array[float] = []
var last_us := 0
var start_us := 0
var physics_start := 0
var report: Array[Dictionary] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	for scene in ["feel_lab", "interaction_lab"]:
		var load_start := Time.get_ticks_usec()
		stage = load("res://scenes/" + scene + ".tscn").instantiate()
		root.add_child(stage)
		var load_ms := (Time.get_ticks_usec() - load_start) / 1000.0
		phase_tick = 0
		await create_timer(1.0).timeout
		samples.clear()
		cpu_samples.clear()
		physics_samples.clear()
		draw_samples.clear()
		start_us = Time.get_ticks_usec()
		last_us = start_us
		physics_start = Engine.get_physics_frames()
		active = true
		await create_timer(8.0).timeout
		active = false
		var elapsed := (Time.get_ticks_usec() - start_us) / 1000000.0
		var slow := 0
		for sample in samples:
			if sample > 25.0: slow += 1
		samples.sort()
		var result := {"scene": scene, "load_ms": load_ms, "frames": samples.size(), "elapsed": elapsed, "median_ms": samples[samples.size()/2], "p95_ms": samples[int(samples.size()*0.95)], "max_ms": samples.back(), "over_25ms": slow, "cpu_mean_ms": _mean(cpu_samples), "physics_mean_ms": _mean(physics_samples), "draw_calls_mean": _mean(draw_samples), "physics_ticks": Engine.get_physics_frames() - physics_start, "max_fps": Engine.max_fps}
		report.append(result)
		print("PROFILE ", JSON.stringify(result))
		for action in GameSettingsStore.ACTION_NAMES: Input.action_release(action)
		paused = false
		stage.queue_free()
		await process_frame
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
	quit()

func _process(_delta: float) -> bool:
	if active:
		var now := Time.get_ticks_usec()
		samples.append((now-last_us)/1000.0)
		last_us = now
		cpu_samples.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000)
		physics_samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000)
		draw_samples.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return false

func _physics_process(_delta: float) -> bool:
	if active and is_instance_valid(stage):
		phase_tick += 1
		stage.player.invulnerable_ticks = 9999
		var direction := "move_right" if phase_tick % 120 < 60 else "move_left"
		Input.action_release("move_left" if direction == "move_right" else "move_right")
		Input.action_press(direction)
		for item in [["jump", 90, 25], ["dash", 65, 18], ["main_attack", 43, 1], ["sub_attack", 23, 1]]:
			if phase_tick % int(item[1]) < int(item[2]): Input.action_press(item[0])
			else: Input.action_release(item[0])
	return false

func _mean(values: Array[float]) -> float:
	var total := 0.0
	for value in values: total += value
	return total / maxf(1, values.size())
