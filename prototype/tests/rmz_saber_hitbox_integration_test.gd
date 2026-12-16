extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const HITBOXES := preload("res://scripts/rmz_saber_hitbox_library.gd")
const ACTOR_LOCAL_ORIGIN := Vector2(2, 12)

var failures := 0
var world: Node2D
var player: FeelPlayer


class DamageProbe:
	extends StaticBody2D

	var collision_size := Vector2(8, 8)
	var hit_count := 0
	var damage_taken := 0
	var last_kind := "-"


	func _init(requested_size: Vector2 = Vector2(8, 8)) -> void:
		collision_size = requested_size


	func _ready() -> void:
		collision_layer = 8
		collision_mask = 0
		var shape := RectangleShape2D.new()
		shape.size = collision_size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		add_child(collision)


	func take_damage(amount: int, _source_position: Vector2, kind: String = "hit") -> void:
		hit_count += 1
		damage_taken += amount
		last_kind = kind


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	world = Node2D.new()
	root.add_child(world)
	player = PLAYER.new() as FeelPlayer
	player.position = Vector2(320, 240)
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process_input(false)
	await process_frame
	await physics_frame

	_test_actor_origin_and_facing_mirror()
	_test_wall_saber_uses_wall_visual_facing()
	await _test_linked_boxes_damage_once()
	await _test_recovery_tick_has_no_damage()
	await _test_air_opening_delay_and_hold_contact()

	world.queue_free()
	await process_frame
	if failures == 0:
		print("RMZ_SABER_HITBOX_INTEGRATION_TEST: PASS")
		quit(0)
	else:
		push_error("RMZ_SABER_HITBOX_INTEGRATION_TEST: %d failure(s)" % failures)
		quit(1)


func _test_actor_origin_and_facing_mirror() -> void:
	_configure_saber("saber_1", 0, -1)
	var source_left := HITBOXES.boxes_for_tick("saber_1", 0, -1)
	var local_left := player.current_saber_hitboxes_local()
	_check(local_left.size() == source_left.size() and local_left.size() == 2, "player exposes both Saber-1 opening boxes")
	for index in mini(local_left.size(), source_left.size()):
		var source_box: Dictionary = source_left[index]
		var local_box: Dictionary = local_left[index]
		var applied_offset := (local_box["center"] as Vector2) - (source_box["center"] as Vector2)
		_check(applied_offset.is_equal_approx(ACTOR_LOCAL_ORIGIN), "Saber-1 box %d includes the actor-local (2,12) origin" % index)

	_configure_saber("saber_1", 0, 1)
	var local_right := player.current_saber_hitboxes_local()
	_check(local_right.size() == local_left.size(), "facing keeps the integrated Saber box count")
	for index in mini(local_left.size(), local_right.size()):
		var left_box: Dictionary = local_left[index]
		var right_box: Dictionary = local_right[index]
		var left_center: Vector2 = left_box["center"]
		var right_center: Vector2 = right_box["center"]
		_check(
			is_equal_approx((left_center.x + right_center.x) * 0.5, ACTOR_LOCAL_ORIGIN.x)
				and is_equal_approx(left_center.y, right_center.y),
			"integrated box %d mirrors around x=2 instead of the CharacterBody origin" % index
		)
		_check(left_box["size"] == right_box["size"], "integrated box %d keeps its dimensions when facing changes" % index)


func _test_wall_saber_uses_wall_visual_facing() -> void:
	_configure_saber("saber_wall", 0, -1, "slide")
	var right_wall_boxes := player.current_saber_hitboxes_local()
	var right_wall_source := HITBOXES.boxes_for_tick("saber_wall", 0, player.private_visual_facing())
	_check(player.private_visual_facing() == 1, "right-wall body faces the surface while gameplay facing points away")
	_check(_boxes_match_source(right_wall_boxes, right_wall_source), "right-wall Saber follows the wall-body visual facing")
	_check(not right_wall_boxes.is_empty() and float((right_wall_boxes[0]["center"] as Vector2).x) < ACTOR_LOCAL_ORIGIN.x, "right-wall Saber collision extends left, away from the surface")

	_configure_saber("saber_wall", 0, 1, "slide")
	var left_wall_boxes := player.current_saber_hitboxes_local()
	var left_wall_source := HITBOXES.boxes_for_tick("saber_wall", 0, player.private_visual_facing())
	_check(player.private_visual_facing() == -1, "left-wall body uses the opposite original OAM facing")
	_check(_boxes_match_source(left_wall_boxes, left_wall_source), "left-wall Saber follows the wall-body visual facing")
	_check(not left_wall_boxes.is_empty() and float((left_wall_boxes[0]["center"] as Vector2).x) > ACTOR_LOCAL_ORIGIN.x, "left-wall Saber collision extends right, away from the surface")

	_check(left_wall_boxes.size() == right_wall_boxes.size(), "both wall sides expose the same linked boxes")
	for index in mini(left_wall_boxes.size(), right_wall_boxes.size()):
		var left_center: Vector2 = left_wall_boxes[index]["center"]
		var right_center: Vector2 = right_wall_boxes[index]["center"]
		_check(is_equal_approx((left_center.x + right_center.x) * 0.5, ACTOR_LOCAL_ORIGIN.x), "wall box %d mirrors around the actor-local origin" % index)


func _test_linked_boxes_damage_once() -> void:
	_configure_saber("saber_2", 0, -1, "", 3, "saber-2-integration")
	var linked_boxes := player.current_saber_hitboxes_local()
	_check(linked_boxes.size() == 3, "Saber-2 integration exposes its three linked opening boxes")
	var probe := _spawn_probe(Vector2(96, 96), player.position + Vector2(-20, -10))
	var landed_labels: Array[String] = []
	var record_landing := func(label: String) -> void: landed_labels.append(label)
	player.attack_landed.connect(record_landing)
	await physics_frame

	player._query_saber_hits()
	_check(probe.hit_count == 1 and probe.damage_taken == 3, "overlapping linked rectangles damage one target only once")
	_check(landed_labels == ["saber-2-integration"], "linked rectangles emit one attack_landed event")
	player._query_saber_hits()
	_check(probe.hit_count == 1, "the same target remains deduplicated for the rest of one attack")

	player.attack_landed.disconnect(record_landing)
	await _remove_probe(probe)


func _test_recovery_tick_has_no_damage() -> void:
	_configure_saber("saber_1", 6, -1, "", 2, "saber-1-recovery")
	_check(player.current_saber_hitboxes_local().is_empty(), "Saber-1 recovery Tick 6 has no integrated collision")
	var probe := _spawn_probe(Vector2(96, 96), player.position + Vector2(-20, -10))
	await physics_frame
	player._query_saber_hits()
	_check(probe.hit_count == 0, "an animation Tick without collision data cannot deal damage")
	await _remove_probe(probe)


func _test_air_opening_delay_and_hold_contact() -> void:
	_configure_saber("saber_air", 0, 1, "", 2, "saber-air")
	var appearing_boxes := HITBOXES.boxes_for_tick("saber_air", 2, 1)
	var air_probe := _spawn_probe(Vector2(8, 8), player.position + ACTOR_LOCAL_ORIGIN + (appearing_boxes[0]["center"] as Vector2))
	await physics_frame

	player._query_saber_hits()
	_check(player.current_saber_hitboxes_local().is_empty() and air_probe.hit_count == 0, "normal air Saber Tick 0 stays hidden and harmless")
	player.saber_visual_tick = 1
	player._query_saber_hits()
	_check(player.current_saber_hitboxes_local().is_empty() and air_probe.hit_count == 0, "normal air Saber Tick 1 stays hidden and harmless")
	player.saber_visual_tick = 2
	player._query_saber_hits()
	_check(not player.current_saber_hitboxes_local().is_empty() and air_probe.hit_count == 1, "normal air Saber first damages on Tick 2 when the blade appears")
	await _remove_probe(air_probe)

	_configure_saber("saber_air_hold", 0, 1, "", 2, "saber-air-hold")
	var hold_boxes := player.current_saber_hitboxes_local()
	_check(
		hold_boxes.size() == 1
			and (hold_boxes[0]["center"] as Vector2).is_equal_approx(Vector2(21, 11))
			and (hold_boxes[0]["size"] as Vector2).is_equal_approx(Vector2(21, 10)),
		"held air Saber keeps the original contact box plus the (2,12) actor offset"
	)
	var hold_probe := _spawn_probe(Vector2(6, 6), player.position + (hold_boxes[0]["center"] as Vector2))
	await physics_frame
	player._query_saber_hits()
	_check(hold_probe.hit_count == 1 and hold_probe.last_kind == "saber-air-hold", "held blade contact reaches the player damage pipeline")
	await _remove_probe(hold_probe)


func _configure_saber(visual_kind: String, visual_tick: int, attack_facing: int, wall_kind: String = "", damage: int = 2, label: String = "integration-saber") -> void:
	player.facing = -1 if attack_facing < 0 else 1
	player.wall_visual_kind = wall_kind
	player.saber_visual_kind = visual_kind
	player.saber_visual_tick = visual_tick
	player.saber_visual_ticks_remaining = 1
	player.attack_data = {"damage": damage, "label": label}
	player.attack_hit_ids.clear()


func _boxes_match_source(local_boxes: Array[Dictionary], source_boxes: Array[Dictionary]) -> bool:
	if local_boxes.size() != source_boxes.size():
		return false
	for index in local_boxes.size():
		var expected_center := ACTOR_LOCAL_ORIGIN + (source_boxes[index]["center"] as Vector2)
		if not (local_boxes[index]["center"] as Vector2).is_equal_approx(expected_center):
			return false
		if local_boxes[index]["size"] != source_boxes[index]["size"]:
			return false
	return true


func _spawn_probe(size: Vector2, position: Vector2) -> DamageProbe:
	var probe := DamageProbe.new(size)
	probe.position = position
	world.add_child(probe)
	return probe


func _remove_probe(probe: DamageProbe) -> void:
	probe.queue_free()
	await process_frame
	await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: %s" % label)
