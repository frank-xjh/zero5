extends SceneTree

const Rules := preload("res://scripts/runtime/route_rules.gd")
const LEVEL := preload("res://scripts/skyway.gd")
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func _run() -> void:
	var session := root.get_node("SessionService")
	session.save_path = "user://skyway_test.json"
	change_scene_to_file("res://scenes/initial_menu.tscn")
	for i in 4: await physics_frame
	current_scene.selected_index = 5
	current_scene._activate_selection()
	for i in 6: await physics_frame
	var stage: Node = current_scene
	var p: FeelPlayer = stage.player
	var shoot := p.action_for_weapon("buster")
	var first: PatrolEnemy = stage.guards[0]
	Input.action_press(shoot)
	await physics_frame
	Input.action_release(shoot)
	for i in 26: await physics_frame
	_check(first.hp < first.max_hp and first.last_hit == "buster", "standing shot must actually damage a patrol")
	var next := 0
	Input.action_press("move_right")
	for tick in 1000:
		if stage.clear or p.death_ticks: break
		if next < LEVEL.DECKS.size()-1 and p.position.x >= LEVEL.DECKS[next].end.x - 14:
			var center: Vector2 = stage.camera.get_screen_center_position()
			var screen := Vector2(Rules.WIDTH, Rules.HEIGHT)
			var view := Rect2(center - screen/2,screen)
			_check(Rules.jump_error(LEVEL.DECKS[next],LEVEL.DECKS[next+1],view).is_empty(),"landing visible at takeoff")
			Input.action_press("jump")
			next += 1
		elif p.velocity.y > 0 and Input.is_action_pressed("jump"):
			Input.action_release("jump")
		if tick % 11 == 0: Input.action_press(shoot)
		else: Input.action_release(shoot)
		await physics_frame
	Input.action_release("move_right")
	Input.action_release("jump")
	Input.action_release(shoot)
	print("Skyway: ",stage.ticks," ticks, ",p.position," HP ",p.hp," jumps ",next)
	_check(stage.clear and stage.lit and stage.retries == 0 and next == 5, "five running jumps reach the flag")
	_check(p.hp == FeelTuning.MAX_HP, "normal jumps and timed shots allow a damage-free clear")
	_check(session.read_save().is_empty(), "training must not save over campaign")
	quit(1 if failures else 0)
