extends SceneTree

var p: FeelPlayer
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label + " " + str(p.position))

func _run() -> void:
	root.get_node("SessionService").save_path = "user://repair_test.json"
	change_scene_to_file("res://scenes/initial_menu.tscn")
	for i in 4: await physics_frame
	current_scene.selected_index = 6
	current_scene._activate_selection()
	for i in 6: await physics_frame
	p = current_scene.player
	_check(current_scene.map.grid.size() == 1050 and get_nodes_in_group("ladder").size() == 2,"room decode")
	_check(p.using_original_zero_sprites, "private actor")
	await _move(680,true)
	_check(p.hp == FeelTuning.MAX_HP,"clear patrols")
	await _climb(289)
	await _move(638)
	await _jump(-1)
	await _move(398)
	await _jump(-1)
	await _move(280)
	await _climb(113)
	await _move(318)
	await _jump(1)
	await _move(558)
	await _jump(1)
	await _move(690)
	_check(current_scene.clear,"finish")
	print("REPAIR LAB ", failures, " failures")
	quit(1 if failures else 0)

func _move(x: float, fire := false) -> void:
	var dir := signf(x - p.position.x)
	var action := "move_right" if dir > 0 else "move_left"
	var attack := p.action_for_weapon("buster")
	Input.action_press(action)
	for i in 380:
		if (x-p.position.x)*dir <= 1 or current_scene.clear: break
		if fire and i%11 == 0: Input.action_press(attack)
		else: Input.action_release(attack)
		await physics_frame
	Input.action_release(attack)
	Input.action_release(action)
	for i in 4: await physics_frame
	print("move ",x," ",p.position)
	_check(absf(x-p.position.x)<6,"approach %s" % x)

func _jump(dir: int) -> void:
	var action := "move_right" if dir > 0 else "move_left"
	Input.action_press(action)
	Input.action_press("jump")
	for i in 48: await physics_frame
	Input.action_release("jump")
	Input.action_release(action)
	for i in 4: await physics_frame
	print("jump ",p.position)

func _climb(y: float) -> void:
	Input.action_press("jump")
	Input.action_press("move_up")
	for i in 112: await physics_frame
	Input.action_release("jump")
	Input.action_release("move_up")
	for i in 4: await physics_frame
	print("climb ",p.position)
	_check(absf(p.position.y-y) < 1,"ladder top")
