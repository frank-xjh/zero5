extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const SCENE := preload("res://scenes/interaction_lab.tscn")
var failures: Array[String] = []
var stage: Node2D
var player: FeelPlayer
var session: Node

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	session = root.get_node("SessionService")
	session.save_path = "user://foundation_test_checkpoint.json"
	root.get_node("SettingsService").config_path = "user://foundation_test_settings.cfg"
	root.get_node("SettingsService").reset_defaults()
	stage = SCENE.instantiate()
	root.add_child(stage)
	current_scene = stage
	await ticks(3)
	player = stage.player
	await _ladder()
	await _platforms()
	await _dash_control()
	await _moving_platform_and_door()
	await _environment()
	await _persistent_enemy_contact()
	await _combat_locks()
	await _dialogue()
	await _crate_and_pickup()
	await _supplies_and_save()
	await _menu()
	await _reload_and_death()
	_release()
	paused = false
	stage.queue_free()
	current_scene = null
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://foundation_test_settings.cfg"))
	if failures.is_empty():
		print("FOUNDATION_TEST: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _ladder() -> void:
	player.position = Vector2(120,125)
	await ticks(3)
	Input.action_press("move_up")
	await ticks(22)
	_check(is_instance_valid(player.ladder), "Up grabs the ladder")
	var before := player.position.y
	await ticks(5)
	_check(is_equal_approx(before - player.position.y, 10.0), "ladder climbs exactly 2 pixels/tick")
	Input.action_release("move_up")
	await ticks(1)
	before = player.position.y
	var frame := player.ladder_tick
	await ticks(5)
	_check(is_equal_approx(player.position.y, before) and player.ladder_tick == frame, "releasing input freezes ladder position and animation")
	Input.action_press("main_attack")
	await ticks(3)
	_check(player.saber_visual_kind == "saber_ladder" and not player.current_saber_hitboxes_local().is_empty(), "ladder Saber has its own body and live hitboxes: %s tick=%d boxes=%d" % [player.saber_visual_kind, player.saber_visual_tick, player.current_saber_hitboxes_local().size()])
	Input.action_release("main_attack")
	await ticks(28)
	Input.action_press("jump")
	await ticks(1)
	Input.action_release("jump")
	_check(not is_instance_valid(player.ladder), "jump detaches from ladder")
	await ticks(25)
	player.position = Vector2(120,125)
	Input.action_press("move_up")
	await ticks(85)
	Input.action_release("move_up")
	await ticks(10)
	_check(not is_instance_valid(player.ladder) and player.is_on_floor() and player.position.y < 50, "ladder top-out lands on the upper platform")

func _platforms() -> void:
	Input.action_press("move_down")
	Input.action_press("jump")
	await ticks(2)
	Input.action_release("jump")
	Input.action_release("move_down")
	await ticks(25)
	_check(player.position.y > 110 and player.is_on_floor(), "down+jump drops through one-way platform onto floor")
	player.position = Vector2(50,125)
	await ticks(2)
	Input.action_press("jump")
	await ticks(1)
	Input.action_press("dash")
	await ticks(1)
	_check(player.air_move_speed == FeelTuning.DASH_SPEED and player.dash_jump_trail_active, "dash during the original early-jump window promotes to dash jump")
	_release()
	await ticks(25)
	player.position = Vector2(50,125)
	await ticks(2)
	Input.action_press("jump")
	await ticks(8)
	Input.action_press("dash")
	await ticks(1)
	_check(player.air_move_speed == FeelTuning.RUN_SPEED, "late airborne dash does not create an air dash")
	_release()

func _environment() -> void:
	player.position = Vector2(350,90)
	player.velocity = Vector2.ZERO
	await ticks(3)
	_check(player.water_factor() == 0.5, "water changes gravity and terminal-speed multiplier")
	player.velocity.y = 0
	await ticks(1)
	_check(is_equal_approx(player.velocity.y, 7.5), "water adds 0.125 pixels/tick velocity")
	player.position = Vector2(430,80)
	await ticks(3)
	_check(player.water_factor() == 1, "leaving water restores normal physics")
	var hazard := EnvironmentArea.new()
	hazard.kind = EnvironmentArea.Kind.DAMAGE
	hazard.position = Vector2(430,125)
	hazard.area_size = Vector2(32,32)
	stage.add_child(hazard)
	player.position = Vector2(430,125)
	player.invulnerable_ticks = 0
	await ticks(3)
	var hp := player.hp
	_check(hp == 13, "hazard contact applies damage")
	player.invulnerable_ticks = 1
	player.hurt_ticks = 0
	player.velocity = Vector2.ZERO
	await ticks(3)
	_check(player.hp < hp, "remaining inside hazard reapplies damage after invulnerability")
	hazard.queue_free()
	await ticks(2)

func _combat_locks() -> void:
	player.position = Vector2(80,125)
	player.invulnerable_ticks = 0
	player.take_damage(1, Vector2(79,125))
	Input.action_press("main_attack")
	Input.action_press("sub_attack")
	await ticks(2)
	_check(player.attack_data.is_empty() and not player.buster_pending, "hurt state blocks initiating either weapon")
	_release()
	await ticks(20)
	player.suppress_menu_close_inputs_until_released()
	Input.action_press("jump")
	var before := player.position.y
	await ticks(3)
	_check(player.position.y >= before - 0.1, "menu confirmation does not leak into a jump")
	_release()
	await ticks(2)

func _dialogue() -> void:
	player.position = Vector2(47,125)
	await ticks(3)
	var terminal: InteractionTerminal
	for child in stage.get_children():
		if child is InteractionTerminal and not child.teleport:
			terminal = child
	terminal.activate()
	_check(paused and player.interaction_locked, "dialogue pauses the world and locks player actions")
	terminal._close()
	_check(not paused and not player.interaction_locked, "dialogue close restores world processing")
	await ticks(2)

func _supplies_and_save() -> void:
	player.hp = 14
	session.tank_energy = 0
	session.collect_health(player, 6)
	_check(player.hp == 16 and session.tank_energy == 4, "health pickup overflow fills reserve tank")
	player.hp = 13
	_check(session.use_tank(player) == 3 and player.hp == 16 and session.tank_energy == 1, "tank consumes only missing health")
	player.spawn_point = Vector2(267,125)
	session.capture_checkpoint()
	_check(session.read_save().get("spawn") == [267.0,125.0], "save round-trip preserves the safe checkpoint: %s, stage=%s" % [session.read_save(), session.stage])
	var file := FileAccess.open(session.save_path, FileAccess.WRITE)
	file.store_string('{"version":1,"scene":"res://scripts/player.gd","spawn":[0,0]}')
	file.close()
	_check(session.read_save().is_empty(), "invalid or unapproved save scene is rejected")
	_check(session.save_checkpoint(), "atomic save can replace malformed save")

func _menu() -> void:
	var menu: SettingsMenu = stage.settings_menu
	stage.manual_paused = true
	paused = true
	menu.open_menu()
	await ticks(18)
	_check(menu.current_page_name() == "EQUIP", "game pause opens equipment")
	menu.set_page(SettingsMenu.PAGE_SYSTEM)
	await ticks(18)
	menu.select_row(2)
	menu._activate_current()
	_check(menu._confirm_action == "title" and current_scene == stage, "return to title requires deliberate second confirmation")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	menu._input(cancel)
	_check(menu._confirm_action.is_empty() and menu.is_menu_open(), "cancel dismisses confirmation without losing the session")
	menu.close_menu()
	await ticks(18)
	_check(not paused, "closing pause resumes the world")

func ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame

func _release() -> void:
	for action in GameSettingsStore.ACTION_NAMES:
		Input.action_release(action)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _moving_platform_and_door() -> void:
	_release()
	var platform: MovingPlatform
	for child in stage.get_children():
		if child is MovingPlatform:
			platform = child
	player.position = platform.position + Vector2(0, -19)
	player.velocity = Vector2.ZERO
	await ticks(5)
	var offset := player.position - platform.position
	await ticks(10)
	_check(player.is_on_floor() and absf((player.position - platform.position).x - offset.x) < 2, "moving platform carries the standing player")
	var door := RoomDoor.new()
	door.starts_open = true
	door.position = Vector2(80,108)
	stage.add_child(door)
	player.position = Vector2(80,125)
	door.close_door()
	_check(door.is_open and door.close_pending, "door defers closure while occupied")
	player.position = Vector2(40,125)
	await ticks(3)
	_check(not door.is_open and not door.collision_is_disabled(), "door closes after player clears the doorway")
	door.queue_free()

func _reload_and_death() -> void:
	var saved_energy: int = session.tank_energy
	session.retry()
	await ticks(5)
	stage = current_scene
	player = stage.player
	_check(player.position.distance_to(Vector2(267,125)) < 1 and session.tank_energy == saved_energy, "retry reconstructs scene at checkpoint and retains inventory")
	var before := stage.get_instance_id()
	player.invulnerable_ticks = 90
	player.kill()
	_check(player.hp == 0 and player.death_ticks == 45, "void death bypasses contact invulnerability and enters death state")
	await ticks(51)
	stage = current_scene
	player = stage.player
	_check(stage.get_instance_id() != before and player.hp == 16 and player.position.distance_to(Vector2(267,125)) < 1, "death restores a fresh playable checkpoint scene")


func _crate_and_pickup() -> void:
	player.position = Vector2(148,125)
	player.facing = 1
	player.hp = 10
	player.velocity = Vector2.ZERO
	player.cancel_weapon_state_for_equipment_change()
	await ticks(3)
	var crate: BreakableCrate
	for child in stage.get_children():
		if child is BreakableCrate:
			crate = child
	for shot in 2:
		Input.action_press("sub_attack")
		await ticks(1)
		Input.action_release("sub_attack")
		await ticks(12)
	_check(not is_instance_valid(crate), "Buster projectiles break the crate through ordinary collision")
	var before := player.hp
	player.position = Vector2(203,125)
	await ticks(3)
	_check(player.hp == mini(16, before + 4), "walking into the dropped pickup heals exactly once")


func _dash_control() -> void:
	_release()
	player.position = Vector2(40,125)
	player.velocity = Vector2.ZERO
	await ticks(3)
	Input.action_press("move_right", 0.4)
	await ticks(8)
	_check(player.velocity.x == 120, "analog movement uses original digital run speed after deadzone")
	Input.action_press("dash")
	await ticks(2)
	Input.action_release("move_right")
	Input.action_press("move_left")
	await ticks(1)
	_check(player.facing == -1 and player.velocity.x == -210, "ordinary ground dash can turn around on direction input")
	Input.action_release("dash")
	await ticks(1)
	Input.action_press("dash")
	await ticks(1)
	_check(player.dash_ticks > 0, "a fresh Dash press is accepted without the old artificial six-tick cooldown")
	_release()
	await ticks(2)


func _persistent_enemy_contact() -> void:
	var enemy := RmzClassicEnemy.new()
	enemy.kind = RmzClassicEnemy.Kind.METTAUR
	enemy.position = Vector2(430,140)
	stage.add_child(enemy)
	player.position = Vector2(430,125)
	player.hp = 16
	player.invulnerable_ticks = 0
	player.velocity = Vector2.ZERO
	await ticks(3)
	var hp := player.hp
	_check(hp < 16, "enemy contact causes initial damage")
	player.position = Vector2(430,125)
	player.invulnerable_ticks = 1
	player.hurt_ticks = 0
	player.velocity = Vector2.ZERO
	await ticks(3)
	_check(player.hp < hp, "enemy contact damages again when invulnerability expires without leaving the area")
	enemy.queue_free()
	await ticks(2)
