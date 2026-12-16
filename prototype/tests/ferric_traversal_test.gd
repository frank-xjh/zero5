extends SceneTree

const FERRIC_SLICE := preload("res://scenes/ferric_slice.tscn")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := FERRIC_SLICE.instantiate()
	root.add_child(stage)
	await process_frame
	await _wait_physics(4)

	Input.action_press("sub_attack")
	await physics_frame
	Input.action_release("sub_attack")
	await _wait_physics(36)
	_check(stage.entrance_switch_activated and not stage.doors[0].is_blocking(), "Buster input toggles the teaching field and opens its settled gate")

	Input.action_press("move_right")
	await _wait_physics(20)
	Input.action_press("dash")
	Input.action_press("jump")
	await _wait_physics(40)
	Input.action_release("dash")
	Input.action_release("jump")
	await _wait_physics(28)
	Input.action_release("move_right")
	await _wait_physics(4)

	_check(stage.player.global_position.x >= 253.0, "run and ground Dash Jump cross the teaching pit and first door")
	_check(stage.current_room == 1, "room-lock camera advances through actual player movement")
	_check(stage.checkpoint.active, "crossing the second-room entrance activates its checkpoint")
	_check(stage.player.spawn_point.is_equal_approx(stage.checkpoint.respawn_position()), "automatic checkpoint activation updates the retry spawn")
	_check(stage.player.spawn_point.x > 245.0 and stage.player.spawn_point.x < 266.0, "retry spawn remains clear of the first door and overhead ledge")

	stage.queue_free()
	await process_frame
	if failures == 0:
		print("FERRIC_TRAVERSAL_TEST: PASS")
		quit(0)
	else:
		push_error("FERRIC_TRAVERSAL_TEST: %d failure(s)" % failures)
		quit(1)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: %s (x=%.2f)" % [label, _player_x()])


func _player_x() -> float:
	var player := get_first_node_in_group("player") as Node2D
	return player.global_position.x if is_instance_valid(player) else -1.0
