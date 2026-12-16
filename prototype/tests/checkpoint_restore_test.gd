extends SceneTree

const FERRIC := preload("res://scenes/ferric_slice.tscn")
var failures: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var session := root.get_node("SessionService")
	session.save_path = "user://checkpoint_restore_test.json"
	var stage: Node2D = FERRIC.instantiate()
	root.add_child(stage)
	current_scene = stage
	await ticks(3)
	stage.entrance_switch_activated = true
	stage._on_entrance_anchor_settled()
	stage.room_enemies[0].force_defeat()
	stage.player.spawn_point = Vector2(252,125)
	session.tank_energy = 7
	session.capture_checkpoint()
	_check(session.read_save().get("world", {}).get("entrance", false), "save records opened route")
	session.retry()
	await ticks(5)
	stage = current_scene
	_check(stage.entrance_switch_activated and stage.current_room == 1 and not stage.doors[0].is_open, "retry restores switch progress and the normal closed-behind room door")
	_check(stage.room_enemies_remaining == 1 and not is_instance_valid(stage.room_enemies[0]), "retry restores defeated-enemy state")
	_check(stage.player.position.distance_to(Vector2(252,125)) < 1, "retry uses safe checkpoint position")
	_check(session.tank_energy == 7, "retry preserves reserve tank")
	stage.room_enemies[1].force_defeat()
	stage.ascent_switch_activated = true
	stage._update_ascent_gate()
	_check(stage.doors[1].is_open, "restored checkpoint can unlock the onward route")
	change_scene_to_file("res://scenes/initial_menu.tscn")
	await ticks(3)
	_check(current_scene.selected_index == 0, "saved session exposes Continue on title")
	current_scene._activate_selection()
	await ticks(5)
	stage = current_scene
	_check(stage.scene_file_path == "res://scenes/ferric_slice.tscn" and stage.entrance_switch_activated and stage.room_enemies_remaining == 1, "Continue restores saved scene, switch progress and defeated enemies")
	current_scene.queue_free()
	current_scene = null
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	if failures.is_empty():
		print("CHECKPOINT_RESTORE_TEST: PASS")
		quit(0)
	else:
		for message in failures: push_error(message)
		quit(1)

func ticks(count: int) -> void:
	for i in count: await physics_frame
	await process_frame

func _check(condition: bool, message: String) -> void:
	if not condition: failures.append(message)
