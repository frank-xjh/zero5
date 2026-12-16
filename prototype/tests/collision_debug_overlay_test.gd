extends SceneTree

const OVERLAY_SCRIPT := preload("res://scripts/collision_debug_overlay.gd")

class MockPlayer:
	extends Node2D

	var saber_boxes: Array[Dictionary] = []

	func current_saber_hitboxes_local() -> Array[Dictionary]:
		return saber_boxes


var failures := 0
var stage: Node2D
var overlay: Node2D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	stage = Node2D.new()
	stage.name = "Stage"
	root.add_child(stage)
	overlay = OVERLAY_SCRIPT.new()
	overlay.name = "CollisionDebugOverlay"
	overlay.position = Vector2(10, 5)
	stage.add_child(overlay)
	await process_frame

	_test_default_and_toggle_api()
	_test_shape_geometry_and_categories()
	_test_collision_polygon_spike_geometry()
	_test_group_fallback_and_disabled_shapes()
	_test_instant_saber_boxes()
	await _test_process_contract()

	stage.queue_free()
	await process_frame
	if failures == 0:
		print("COLLISION_DEBUG_OVERLAY_TEST: PASS")
		quit(0)
	else:
		push_error("COLLISION_DEBUG_OVERLAY_TEST: %d failure(s)" % failures)
		quit(1)


func _test_default_and_toggle_api() -> void:
	_check(not overlay.is_enabled() and not overlay.visible, "overlay is hidden by default")
	_check(overlay.toggle() and overlay.is_enabled() and overlay.visible, "toggle enables the overlay")
	overlay.set_enabled(false)
	_check(not overlay.is_enabled() and not overlay.visible, "set_enabled(false) hides the overlay")
	overlay.set_enabled(false)
	_check(not overlay.is_enabled(), "setting the current state is idempotent")


func _test_shape_geometry_and_categories() -> void:
	var world_body := StaticBody2D.new()
	world_body.name = "WorldBody"
	world_body.position = Vector2(30, 20)
	world_body.collision_layer = 1
	stage.add_child(world_body)
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(8, 4)
	var rectangle_node := _add_shape(world_body, rectangle, Vector2(2, 3), "WorldRectangle")

	var player_body := CharacterBody2D.new()
	player_body.name = "PlayerBody"
	player_body.collision_layer = 2
	stage.add_child(player_body)
	var capsule := CapsuleShape2D.new()
	capsule.radius = 3.0
	capsule.height = 12.0
	var capsule_node := _add_shape(player_body, capsule, Vector2.ZERO, "PlayerCapsule")

	var buster := Area2D.new()
	buster.name = "Buster"
	buster.collision_layer = 4
	buster.add_to_group("player_buster")
	stage.add_child(buster)
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	var circle_node := _add_shape(buster, circle, Vector2.ZERO, "BusterCircle")

	var target := StaticBody2D.new()
	target.name = "Damageable"
	target.collision_layer = 8
	target.add_to_group("damageable")
	stage.add_child(target)
	var convex := ConvexPolygonShape2D.new()
	convex.points = PackedVector2Array([Vector2(-3, 2), Vector2(0, -4), Vector2(5, 2)])
	var convex_node := _add_shape(target, convex, Vector2.ZERO, "DamageableConvex")

	var hazard := Area2D.new()
	hazard.name = "Hazard"
	hazard.collision_layer = 16
	stage.add_child(hazard)
	var segment := SegmentShape2D.new()
	segment.a = Vector2(-5, 0)
	segment.b = Vector2(5, 0)
	var segment_node := _add_shape(hazard, segment, Vector2.ZERO, "HazardSegment")

	var records: Array[Dictionary] = overlay.collect_draw_data(stage)
	var rectangle_record := _record_for_source(records, rectangle_node)
	_check(rectangle_record.get("category") == "world" and rectangle_record.get("shape_type") == "rectangle", "World rectangle is classified gray")
	var rectangle_points: PackedVector2Array = rectangle_record.get("points", PackedVector2Array())
	_check(rectangle_points.size() == 4, "rectangle exports four exact corners")
	_check_vec(rectangle_points[0], Vector2(18, 16), "geometry is converted from world into overlay-local coordinates")
	_check_vec(rectangle_points[2], Vector2(26, 20), "rectangle keeps its configured size after conversion")

	var capsule_record := _record_for_source(records, capsule_node)
	_check(capsule_record.get("category") == "player" and (capsule_record.get("points") as PackedVector2Array).size() == 24, "Player capsule is classified green and tessellated")
	var circle_record := _record_for_source(records, circle_node)
	_check(circle_record.get("category") == "buster" and (circle_record.get("points") as PackedVector2Array).size() == 24, "Buster circle is classified blue and tessellated")
	var convex_record := _record_for_source(records, convex_node)
	_check(convex_record.get("category") == "damageable" and (convex_record.get("points") as PackedVector2Array).size() == 3, "Damageable convex polygon is classified orange")
	var segment_record := _record_for_source(records, segment_node)
	_check(segment_record.get("category") == "hazard" and not bool(segment_record.get("closed")), "Hazard segment is classified red and remains open")
	_check(overlay.color_for_category("saber") != overlay.color_for_category("buster"), "Saber and Buster use distinct attack colors")


func _test_group_fallback_and_disabled_shapes() -> void:
	var grouped_parent := Node2D.new()
	grouped_parent.name = "GroupedDamageable"
	grouped_parent.add_to_group("damageable")
	stage.add_child(grouped_parent)
	var layerless_area := Area2D.new()
	layerless_area.collision_layer = 0
	grouped_parent.add_child(layerless_area)
	var grouped_shape := _add_shape(layerless_area, RectangleShape2D.new(), Vector2.ZERO, "GroupedShape")
	var disabled_shape := _add_shape(layerless_area, RectangleShape2D.new(), Vector2.ZERO, "DisabledShape")
	disabled_shape.disabled = true
	var records: Array[Dictionary] = overlay.collect_draw_data(stage)
	_check(_record_for_source(records, grouped_shape).get("category") == "damageable", "ancestor group classifies a layerless child shape")
	_check(_record_for_source(records, disabled_shape).is_empty(), "disabled collision shapes are omitted")


func _test_collision_polygon_spike_geometry() -> void:
	var hazard := Area2D.new()
	hazard.name = "SpikeStrip"
	hazard.position = Vector2(70, 50)
	hazard.collision_layer = 16
	stage.add_child(hazard)
	var spike_polygon := CollisionPolygon2D.new()
	spike_polygon.name = "IndividualSpikeTeeth"
	spike_polygon.position = Vector2(2, -1)
	spike_polygon.build_mode = CollisionPolygon2D.BUILD_SOLIDS
	spike_polygon.polygon = PackedVector2Array([
		Vector2(-12, 6), Vector2(-8, -6), Vector2(-4, 6),
		Vector2(0, -6), Vector2(4, 6), Vector2(8, -6),
		Vector2(12, 6), Vector2(12, 9), Vector2(-12, 9),
	])
	hazard.add_child(spike_polygon)
	var records: Array[Dictionary] = overlay.collect_draw_data(stage)
	var record := _record_for_polygon_source(records, spike_polygon)
	var points: PackedVector2Array = record.get("points", PackedVector2Array())
	_check(record.get("category") == "hazard", "solid CollisionPolygon2D spike teeth are classified red")
	_check(record.get("shape_type") == "collision_polygon_solid" and bool(record.get("filled")), "solid spike polygon exports a filled closed draw record")
	_check(points.size() == 9, "every individual spike tooth and base point is preserved")
	_check_vec(points[0], Vector2(50, 50), "spike polygon coordinates are converted into overlay-local space")
	_check_vec(points[5], Vector2(70, 38), "later spike teeth retain their exact local geometry")

	var segment_polygon := CollisionPolygon2D.new()
	segment_polygon.name = "SegmentBoundary"
	segment_polygon.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	segment_polygon.polygon = PackedVector2Array([Vector2.ZERO, Vector2(10, 0), Vector2(10, 8)])
	hazard.add_child(segment_polygon)
	records = overlay.collect_draw_data(stage)
	var segment_record := _record_for_polygon_source(records, segment_polygon)
	_check(segment_record.get("shape_type") == "collision_polygon_segments" and not bool(segment_record.get("filled")), "segment CollisionPolygon2D draws a closed outline without fill")
	segment_polygon.disabled = true
	_check(_record_for_polygon_source(overlay.collect_draw_data(stage), segment_polygon).is_empty(), "disabled CollisionPolygon2D geometry is omitted")


func _test_instant_saber_boxes() -> void:
	var player := MockPlayer.new()
	player.name = "MockPlayer"
	player.position = Vector2(50, 40)
	player.saber_boxes = [
		{"center": Vector2(12, -4), "size": Vector2(18, 8)},
		{"center": Vector2(24, -10), "size": Vector2(8, 14)},
	]
	stage.add_child(player)
	overlay.bind_player(player)
	var records: Array[Dictionary] = overlay.collect_draw_data(stage)
	var saber_records := _records_for_category(records, "saber")
	_check(saber_records.size() == 2, "each instantaneous Saber rectangle remains independently visible")
	var first_points: PackedVector2Array = saber_records[0].get("points", PackedVector2Array())
	_check_vec(first_points[0], Vector2(43, 27), "Saber local box uses the bound player's world transform")
	player.saber_boxes = []
	_check(_records_for_category(overlay.collect_draw_data(stage), "saber").is_empty(), "Saber records disappear as soon as the active frame has no boxes")
	player.queue_free()


func _test_process_contract() -> void:
	_check(overlay.process_mode == Node.PROCESS_MODE_ALWAYS, "overlay continues processing during pause and hitstop")
	overlay.set_enabled(true)
	await process_frame
	paused = true
	_check(overlay.is_enabled() and overlay.visible, "overlay remains enabled while SceneTree is paused")
	paused = false
	overlay.set_enabled(false)


func _add_shape(parent: Node, shape: Shape2D, position: Vector2, node_name: String) -> CollisionShape2D:
	var collision := CollisionShape2D.new()
	collision.name = node_name
	collision.position = position
	collision.shape = shape
	parent.add_child(collision)
	return collision


func _record_for_source(records: Array[Dictionary], source: CollisionShape2D) -> Dictionary:
	for record: Dictionary in records:
		if record.get("source") == source:
			return record
	return {}


func _record_for_polygon_source(records: Array[Dictionary], source: CollisionPolygon2D) -> Dictionary:
	for record: Dictionary in records:
		if record.get("source") == source:
			return record
	return {}


func _records_for_category(records: Array[Dictionary], category: String) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for record: Dictionary in records:
		if String(record.get("category", "")) == category:
			matches.append(record)
	return matches


func _check_vec(actual: Vector2, expected: Vector2, message: String) -> void:
	_check(actual.distance_to(expected) <= 0.01, "%s (actual %s)" % [message, actual])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: %s" % message)
