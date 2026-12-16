extends SceneTree

const CHECKPOINT := preload("res://scripts/checkpoint.gd")
const ROOM_DOOR := preload("res://scripts/room_door.gd")
const PATROL_ENEMY := preload("res://scripts/patrol_enemy.gd")
const BUSTER_SHOT := preload("res://scripts/buster_shot.gd")

var failures := 0


class TestPlayer:
	extends CharacterBody2D

	var spawn_point := Vector2.ZERO
	var damage_taken := 0
	var last_damage_kind := "-"


	func _ready() -> void:
		collision_layer = 2
		collision_mask = 1 | 16
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14, 30)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		add_child(collision)
		add_to_group("player")


	func take_damage(amount: int, _source_position: Vector2, kind: String = "contact") -> void:
		damage_taken += amount
		last_damage_kind = kind


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_checkpoint()
	await _test_room_door()
	await _test_patrol_enemy()

	if failures == 0:
		print("GAMEPLAY_COMPONENTS_TEST: PASS")
		quit(0)
	else:
		push_error("GAMEPLAY_COMPONENTS_TEST: %d failure(s)" % failures)
		quit(1)


func _test_checkpoint() -> void:
	var player := TestPlayer.new()
	player.position = Vector2(8, 80)
	root.add_child(player)
	var checkpoint: Area2D = CHECKPOINT.new()
	checkpoint.position = Vector2(80, 80)
	checkpoint.spawn_offset = Vector2(3, -2)
	root.add_child(checkpoint)
	var activations: Array[Vector2] = []
	checkpoint.activated.connect(func(_checkpoint, _player, respawn: Vector2) -> void: activations.append(respawn))
	await process_frame

	_check(checkpoint.collision_layer == 0 and checkpoint.collision_mask == 2, "checkpoint only masks Player layer 2")
	player.global_position = checkpoint.global_position
	await _wait_physics(3)
	var expected: Vector2 = checkpoint.global_position + checkpoint.spawn_offset
	_check(checkpoint.active, "checkpoint activates when a Player body enters")
	_check(player.spawn_point.is_equal_approx(expected), "checkpoint updates the player's respawn point")
	_check(activations.size() == 1 and activations[0].is_equal_approx(expected), "checkpoint emits its respawn position once")

	checkpoint.deactivate()
	_check(not checkpoint.active, "checkpoint can be reset by a room controller")
	player.queue_free()
	checkpoint.queue_free()
	await process_frame


func _test_room_door() -> void:
	var door: StaticBody2D = ROOM_DOOR.new()
	door.position = Vector2(120, 80)
	root.add_child(door)
	var events: Array[String] = []
	door.opened.connect(func(_door) -> void: events.append("open"))
	door.closed.connect(func(_door) -> void: events.append("close"))
	await process_frame

	_check(door.collision_layer == 1 and door.collision_mask == 0, "room door blocks on World layer 1")
	_check(door.is_blocking() and not door.collision_is_disabled(), "room door starts closed with collision enabled")
	door.open_door()
	await process_frame
	_check(door.is_open and door.collision_is_disabled(), "opening the room door disables collision")
	door.close_door()
	await process_frame
	_check(door.is_blocking() and not door.collision_is_disabled(), "closing the room door restores collision")
	_check(events == ["open", "close"], "room door emits open and close signals once")

	door.queue_free()
	await process_frame


func _test_patrol_enemy() -> void:
	var enemy: CharacterBody2D = PATROL_ENEMY.new()
	enemy.position = Vector2(180, 80)
	enemy.move_speed = 0.0
	enemy.patrol_distance = 0.0
	enemy.gravity = 0.0
	root.add_child(enemy)
	await process_frame

	_check(enemy.collision_layer == 8 and enemy.collision_mask == 1, "enemy body is Damageable 8 and collides with World 1")
	_check(enemy._contact_area.collision_layer == 16 and enemy._contact_area.collision_mask == 2, "enemy contact area is Hazard 16 and masks Player 2")
	enemy.take_damage(2, Vector2.ZERO, "saber")
	_check(enemy.hp == enemy.max_hp - 2 and enemy.last_hit == "saber", "Saber damage uses the damageable contract")

	var shot := BUSTER_SHOT.new() as FeelBusterShot
	shot.position = enemy.position + Vector2(-16, 0)
	shot.direction = 1
	root.add_child(shot)
	await _wait_physics(8)
	_check(enemy.hp == enemy.max_hp - 2 - FeelTuning.BUSTER_NORMAL_DAMAGE and enemy.last_hit == "buster", "Buster projectile damages the patrol enemy on layer 8")

	var player := TestPlayer.new()
	player.position = enemy.position + Vector2(48, 0)
	root.add_child(player)
	await process_frame
	player.global_position = enemy.global_position
	await _wait_physics(3)
	_check(player.damage_taken == enemy.contact_damage and player.last_damage_kind == "enemy_contact", "enemy Hazard area deals contact damage to Player")

	var patrol: CharacterBody2D = PATROL_ENEMY.new()
	patrol.position = Vector2(280, 80)
	patrol.gravity = 0.0
	patrol.move_speed = 60.0
	patrol.patrol_distance = 8.0
	patrol.initial_direction = 1
	root.add_child(patrol)
	await process_frame
	var start_x: float = patrol.position.x
	await _wait_physics(6)
	_check(patrol.position.x > start_x, "patrol enemy advances in its initial direction")
	await _wait_physics(12)
	_check(absf(patrol.position.x - patrol.patrol_origin_x) <= patrol.patrol_distance + 2.0, "patrol enemy turns within its configured range")

	player.queue_free()
	enemy.queue_free()
	patrol.queue_free()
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
