extends SceneTree

var player: FeelPlayer
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var lab := preload("res://scenes/feel_lab.tscn").instantiate()
	root.add_child(lab)
	player = lab.player
	await _wait(4)
	# The actual training tunnel has a 23 px opening, the dash body needs 22.
	for right in [true, false]:
		await _place(Vector2(632 if right else 704,125))
		player.facing = 1 if right else -1
		Input.action_press("dash")
		await _wait(10)
		Input.action_release("dash")
		await _wait(1)
		_check(player._dash_shape_active and not player.dash_ticks, "release inside keeps the low profile")
		Input.action_press("jump")
		await _wait(2)
		Input.action_release("jump")
		_check(player.is_on_floor() and absf(player.position.y - 125) < 0.2, "low roof blocks jump")
		await _wait(25)
		var x := player.position.x
		_check((x >= 695.5 if right else x <= 640.5) and not player._dash_shape_active, "released dash clears roof in either direction, x=%s" % x)
		await _wait(5)
		_check(absf(player.position.x - x) < 0.1, "automatic slide stops immediately outside")
	await _place(Vector2(632,125))
	Input.action_press("dash")
	await _wait(10)
	Input.action_release("dash")
	Input.action_press("move_left")
	await _wait(18)
	Input.action_release("move_left")
	_check(player.position.x < 640 and not player._dash_shape_active, "can reverse out of the tunnel")
	# The block ends at x=552. Leave space for the 13 px dash half-width.
	await _place(Vector2(568,125))
	Input.action_press("dash")
	await _wait(31)
	_check(player.position.x > 648 and player.position.x < 688 and player._dash_shape_active and player.dash_ticks == 0, "dash expires under the roof")
	Input.action_release("dash")
	await _wait(28)
	_check(player.position.x >= 695.5 and not player._dash_shape_active, "expired dash finishes crossing")
	lab.queue_free()
	await process_frame

	var level := preload("res://scenes/interaction_lab.tscn").instantiate()
	root.add_child(level)
	player = level.player
	var shelf := OneWayPlatform.new()
	shelf.position = Vector2(81,110)
	level.add_child(shelf)
	await _place(Vector2(80,125))
	Input.action_press("dash")
	Input.action_press("jump")
	await _wait(2)
	_check(player.velocity.y < 0 and player.dash_jump_trail_active, "one-way underside permits dash jump")
	Input.action_release("jump")
	Input.action_release("dash")
	level.queue_free()
	await process_frame
	print("CLEARANCE_TEST: ", failures, " failures")
	quit(1 if failures else 0)

func _place(at: Vector2) -> void:
	player.respawn()
	player.global_position = at
	await _wait(3)

func _wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame
	await process_frame

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
