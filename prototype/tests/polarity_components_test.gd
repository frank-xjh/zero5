extends SceneTree

const POLARITY_ANCHOR := preload("res://scripts/polarity_anchor.gd")
const POLARITY_SWITCH := preload("res://scripts/polarity_switch.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_anchor()
	await _test_switch()

	if failures == 0:
		print("POLARITY_COMPONENTS_TEST: PASS")
		quit(0)
	else:
		push_error("POLARITY_COMPONENTS_TEST: %d failure(s)" % failures)
		quit(1)


func _test_anchor() -> void:
	var anchor: AnimatableBody2D = POLARITY_ANCHOR.new()
	anchor.position = Vector2(120, 80)
	anchor.red_target_offset = Vector2(-12, 0)
	anchor.blue_target_offset = Vector2(12, 0)
	anchor.move_speed = 120.0
	anchor.platform_size = Vector2(36, 10)
	anchor.starting_polarity = 1
	root.add_child(anchor)
	await process_frame
	await physics_frame

	_check(anchor.collision_layer == 1 and anchor.collision_mask == 0, "anchor is a standable World layer 1 body")
	_check(anchor.position.is_equal_approx(Vector2(108, 80)), "anchor snaps to the configured red relative target")
	_check(anchor.target_position().is_equal_approx(Vector2(108, 80)) and anchor.is_settled(), "anchor reports its initial target as settled")
	var shape := anchor._collision.shape as RectangleShape2D
	_check(shape != null and shape.size == Vector2(36, 10), "anchor collision follows the configured platform size")

	var settlements: Array[int] = []
	anchor.settled.connect(func(_anchor, polarity: int) -> void: settlements.append(polarity))
	var accepted: bool = anchor.set_polarity(-1)
	# SceneTree resumes on the boundary before the anchor update, so observe one boundary later.
	await _wait_physics(2)
	_check(accepted and anchor.position.x > 108.0 and anchor.position.x < 132.0 and not anchor.is_settled(), "changing polarity starts smooth motion toward the blue target")
	await _wait_physics(16)
	_check(anchor.position.is_equal_approx(Vector2(132, 80)), "anchor reaches the configured blue relative target")
	_check(anchor.is_settled() and settlements == [-1], "anchor emits settled once with the reached polarity")
	_check(not anchor.set_polarity(0) and not anchor.set_polarity(-1), "anchor rejects zero and redundant polarity requests")

	anchor.queue_free()
	await process_frame


func _test_switch() -> void:
	var polarity_switch: StaticBody2D = POLARITY_SWITCH.new()
	polarity_switch.starting_polarity = 1
	polarity_switch.cooldown_ticks = 3
	root.add_child(polarity_switch)
	await process_frame

	_check(polarity_switch.collision_layer == 8 and polarity_switch.collision_mask == 0, "switch uses the Damageable layer 8 contract")
	_check(polarity_switch.is_in_group("damageable") and polarity_switch.is_red(), "switch starts red and is discoverable as damageable")
	var requests: Array[int] = []
	polarity_switch.polarity_requested.connect(func(polarity: int) -> void: requests.append(polarity))

	polarity_switch.take_damage(2, Vector2.ZERO, "saber")
	_check(polarity_switch.polarity == -1 and polarity_switch.last_hit == "saber" and requests == [-1], "Saber damage requests blue polarity")
	polarity_switch.take_damage(1, Vector2.ZERO, "buster")
	_check(requests == [-1], "cooldown debounces another weapon hit")
	# As above, sample after the switch has processed all three cooldown ticks.
	await _wait_physics(4)
	_check(polarity_switch.can_trigger(), "switch cooldown is measured in fixed physics ticks")
	polarity_switch.take_damage(1, Vector2.ZERO, "buster")
	_check(polarity_switch.polarity == 1 and polarity_switch.last_hit == "buster" and requests == [-1, 1], "Buster damage requests red polarity after cooldown")
	_check(not polarity_switch.set_polarity(0), "switch rejects a zero polarity request")

	polarity_switch.queue_free()
	await process_frame


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
