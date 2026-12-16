extends SceneTree

const LEVEL := "res://scenes/foundry.tscn"
const PROGRESS := preload("res://scripts/foundry_progress.gd")
var failures := 0
var stage: Node
var player: FeelPlayer
var session: Node

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	session = root.get_node("SessionService")
	session.save_path = "user://test_foundry_safety.json"
	change_scene_to_file(LEVEL)
	await _wait(6)
	stage = current_scene
	player = stage.player
	var sensor := player.get_node("Hurtbox")
	_check(sensor.box.size == Vector2(13,27), "standing sensor is inset")
	Input.action_press("dash")
	await _wait(3)
	_check(sensor.box.size == Vector2(20,18) and player._body_shape.size == Vector2(26,22), "dash collision and hurtbox are independent")
	Input.action_release("dash")
	await _wait(3)
	var config := root.get_node("SettingsService")
	config.assist_jump = true
	player.position = Vector2(280,125)
	player.velocity = Vector2.ZERO
	await _wait(3)
	Input.action_press("move_right")
	for i in 30:
		await physics_frame
		if not player.is_on_floor(): break
	await _wait(1)
	Input.action_press("jump")
	await _wait(2)
	_check(player.velocity.y < 0, "assisted jump after leaving a ledge")
	Input.action_release("jump")
	Input.action_release("move_right")
	config.assist_jump = false
	player.position = Vector2(200,125)
	player.velocity = Vector2.ZERO
	await _wait(5)
	stage.switches[0].take_damage(2,player.position)
	await _wait(3)
	player.position = Vector2(495,125)
	await _wait(6)
	_check(stage.checkpoint_index == 1 and not session.read_save().is_empty(), "checkpoint written")
	_check(not PROGRESS.valid(stage.capture_progress(),[495,120]),"reject invalid spawn")
	player.position = Vector2(608,149)
	await _wait(5)
	_check(player.death_ticks > 0,"furnace kills player")
	await _wait(110)
	stage = current_scene
	player = stage.player
	_check(player.position.distance_to(Vector2(495,125)) < 1 and player.hp == 16 and stage.relays == 1 and stage.gates[0].is_open, "safe restore with relay and gate")
	# Place the encounter in an isolated test state. The route test reaches it unaided.
	stage.relays = 3
	player.position = Vector2(1723,125)
	await _wait(3)
	var boss: ScrapBehemoth = stage.boss
	_check(stage.in_arena and boss.contact_size == Vector2(36,25),"compact contact area")
	for x in [1723,1800,1889]:
		for offset in [-6,0]:
			var dir := 1 if x == 1889 else -1
			boss.position = Vector2(x - dir*80,126)
			boss.velocity = Vector2.ZERO
			boss.facing = dir
			boss._enter_state(ScrapBehemoth.State.STALK)
			player.position = Vector2(x,125)
			player.velocity = Vector2.ZERO
			player.invulnerable_ticks = 5
			await _wait(6)
			player.hp = 16
			boss._enter_state(ScrapBehemoth.State.WINDUP)
			await _wait(boss.windup_duration_ticks + offset)
			var direction := "move_left" if dir == 1 else "move_right"
			Input.action_press(direction)
			Input.action_press("jump")
			await _wait(26)
			Input.action_release(direction)
			await _wait(24)
			Input.action_release("jump")
			_check(player.hp == 16 and (boss.position.x-player.position.x)*dir > 25, "crossing x=%d offset=%d" % [x,offset])
	boss._enter_state(ScrapBehemoth.State.RECOVER)
	player.position = boss.position
	await _wait(7)
	_check(player.hp == 16 and not boss.can_touch(),"recovery permits close attacks")
	boss._enter_state(ScrapBehemoth.State.WINDUP)
	player.position = boss.position
	await _wait(3)
	_check(player.hp == 13, "contact resumes outside recovery")
	change_scene_to_file("res://scenes/initial_menu.tscn")
	await _wait(4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	print("FOUNDRY SAFETY failures: ",failures)
	quit(1 if failures else 0)

func _wait(n: int) -> void:
	for i in n: await physics_frame

func _check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)
	else:
		print("PASS ",label)
