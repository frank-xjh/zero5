extends SceneTree

# End-to-end replay. Drive the same actions as a keyboard; never set position,
# HP, relay state, enemy AI or platform transforms to advance the mission.
var stage: Node
var p: FeelPlayer
var clock := 0
var session: Node
var failures: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	session = root.get_node("SessionService")
	session.save_path = "user://test_foundry_replay.json"
	change_scene_to_file("res://scenes/initial_menu.tscn")
	for i in 4: await physics_frame
	current_scene.selected_index = 1
	current_scene._activate_selection()
	for i in 6: await physics_frame
	stage = current_scene
	p = stage.player
	await _walk(270)
	await _leap(345)
	await _leap(432)
	await _walk(565)
	await _leap(645)
	await _walk(728)
	Input.action_press("move_up")
	for i in 82: await _tick(false)
	Input.action_release("move_up")
	print("upper ",p.position)
	for i in 27: await _tick()
	await _walk(1020)
	var shuttle: MovingPlatform
	for child in stage.get_node("World").get_children():
		if child is MovingPlatform:
			shuttle = child
	for i in 350:
		if shuttle.position.x <= 1070 and shuttle._forward:
			break
		await _tick()
	await _leap(1094)
	for i in 155:
		if p.position.x >= 1143: break
		await _tick()
	await _leap(1220)
	# Wait for a grounded shot to power the last rail before committing.
	for i in 42:
		if stage.relays == 3: break
		await _tick()
	_check(stage.relays == 3, "last relay reachable from the landing")
	await _walk(1272)
	await _leap(1340)
	await _leap(1420)
	await _walk(1584)
	await _leap(1664)
	await _walk(1720)
	_check(stage.in_arena and stage.relays == 3,"all three gates and boss trigger")
	_check(session.read_save().get("spawn",[])[0] == 1560,"last checkpoint on disk")
	var dodge := 0
	var last := ""
	for i in 1150:
		if stage.clear: break
		var boss: ScrapBehemoth = stage.boss
		var dx := boss.position.x - p.position.x
		if boss.get_state_name() != last:
			last = boss.get_state_name()
			print("boss ",last," hp ",boss.hp," player ",p.hp," gap ",dx)
		if boss.current_state == ScrapBehemoth.State.CHARGE and absf(dx) <= 85 and p.is_on_floor() and not dodge:
			dodge = 39
			Input.action_press("jump")
		if dodge:
			dodge -= 1
			if not dodge: Input.action_release("jump")
		if p.facing != signi(int(dx)) and absf(dx)>12:
			Input.action_press("move_right" if dx>0 else "move_left")
		await _tick()
		Input.action_release("move_right")
		Input.action_release("move_left")
	_check(stage.clear, "boss defeated using movement and attacks")
	for i in 70: await physics_frame
	_check(paused and stage.finish_delay == 0 and session.read_save().world.clear,"results and completion save")
	paused = false
	_check(session.continue_game(),"continue loads mission record")
	for i in 8: await physics_frame
	_check(current_scene.clear and paused,"continue restores results")
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	current_scene._unhandled_input(accept)
	for i in 4: await physics_frame
	_check(not paused and current_scene.scene_file_path.ends_with("initial_menu.tscn"),"results return to title")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	print("FOUNDRY ROUTE: ",clock," ticks; ",failures)
	quit(0 if failures.is_empty() else 1)

func _walk(x: float) -> void:
	Input.action_press("move_right")
	for i in 300:
		if p.position.x >= x - 1: break
		await _tick()
	Input.action_release("move_right")
	await _tick()
	print("walk ",x," ",p.position," hp ",p.hp," relays ",stage.relays)
	if absf(p.position.x-x) > 4: _abort("blocked at %s" % x)

func _leap(x: float) -> void:
	Input.action_press("jump")
	Input.action_press("move_right")
	for i in 58:
		if p.position.x >= x - 1: Input.action_release("move_right")
		await _tick()
		if i>6 and p.is_on_floor(): break
	Input.action_release("move_right")
	Input.action_release("jump")
	await _tick()
	print("jump ",x," ",p.position," hp ",p.hp)

func _tick(fire := true) -> void:
	if fire and clock % 13 == 0:
		Input.action_press("sub_attack")
	else:
		Input.action_release("sub_attack")
	clock += 1
	await physics_frame
	if not is_instance_valid(p) or p.death_ticks:
		_abort("death or restart at tick %d" % clock)

func _abort(msg: String) -> void:
	push_error(msg + " player " + str(p.position if is_instance_valid(p) else Vector2.ZERO))
	quit(1)

func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		push_error(msg)
