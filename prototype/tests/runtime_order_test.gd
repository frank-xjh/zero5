extends SceneTree

var failed := false

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true

func _run() -> void:
	var first := await _trace(false)
	var second := await _trace(true)
	_expect(first == second, "reordering actors changed the replay")
	print("RUNTIME trace=",hash(first)," samples=",first.size())
	quit(1 if failed else 0)

func _trace(reverse: bool) -> Array:
	change_scene_to_file("res://scenes/skyway.tscn")
	for i in 5: await physics_frame
	var stage := current_scene
	var p: FeelPlayer = stage.player
	var inputs: FrameSnapshot = root.get_node("FrameInput")
	if reverse:
		stage.move_child(p,-1)
		for guard in stage.guards:
			stage.move_child(guard,0)
	var result := []
	Input.action_press("move_right")
	for tick in 42:
		if tick == 7: Input.action_press("jump")
		if tick == 16: Input.action_release("jump")
		if tick == 28: Input.action_release("move_right")
		await physics_frame
		result.append([p.position,p.velocity,p.state,stage.guards[0].position,stage.camera.position])
	_expect(p.is_on_floor() and p.position.x > 65,"movement and landing")
	var sample := inputs.frame
	paused = true
	Input.action_press("dash")
	_expect(not inputs.held("dash"),"snapshot changed in the middle of a tick")
	var at := p.position
	for i in 3: await physics_frame
	_expect(inputs.held("dash") and inputs.frame == sample+3 and p.position == at,"pause clocks")
	Input.action_release("dash")
	paused = false
	for i in 2: await physics_frame
	# Two same-tick projectiles. Opposite creation order must yield the same hit.
	for side in ([1,-1] if reverse else [-1,1]):
		var bolt := ScrapProjectile.new()
		bolt.position = p.position + Vector2(side*4,0)
		bolt.damage = 3 if side == 1 else 1
		bolt.velocity = Vector2.ZERO
		bolt.projectile_gravity = 0
		stage.add_child(bolt)
		bolt.collision_mask = 1
	for i in 4: await physics_frame
	_expect(p.hp == FeelTuning.MAX_HP-3 and p.velocity.x < 0,"strongest impact should win once")
	result.append([p.position,p.velocity,p.hp,p.hurt_ticks])
	return result
