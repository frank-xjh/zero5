class_name CollisionDebugOverlay
extends Node2D

const CATEGORY_PLAYER := "player"
const CATEGORY_HURT := "hurtbox"
const CATEGORY_SABER := "saber"
const CATEGORY_BUSTER := "buster"
const CATEGORY_DAMAGEABLE := "damageable"
const CATEGORY_HAZARD := "hazard"
const CATEGORY_WORLD := "world"
const CATEGORY_OTHER := "other"

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_PLAYER_ATTACK := 4
const LAYER_DAMAGEABLE := 8
const LAYER_HAZARD := 16

const CATEGORY_COLORS := {
	CATEGORY_HURT: Color("ffe76b"),
	CATEGORY_PLAYER: Color(0.25, 1.0, 0.48, 0.95),
	CATEGORY_SABER: Color(0.20, 1.0, 0.92, 0.98),
	CATEGORY_BUSTER: Color(0.25, 0.58, 1.0, 0.96),
	CATEGORY_DAMAGEABLE: Color(1.0, 0.58, 0.20, 0.96),
	CATEGORY_HAZARD: Color(1.0, 0.24, 0.31, 0.98),
	CATEGORY_WORLD: Color(0.72, 0.76, 0.82, 0.88),
	CATEGORY_OTHER: Color(0.94, 0.88, 0.30, 0.90),
}

const CURVE_SEGMENTS := 24
const OUTLINE_WIDTH := 1.0
const FILL_ALPHA := 0.12

var _debug_enabled := false
var _player: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_as_relative = false
	z_index = 2048
	visible = _debug_enabled
	set_process(true)


func _process(_delta: float) -> void:
	if _debug_enabled:
		queue_redraw()


func set_enabled(value: bool) -> void:
	if _debug_enabled == value:
		return
	_debug_enabled = value
	visible = value
	queue_redraw()


func toggle() -> bool:
	set_enabled(not _debug_enabled)
	return _debug_enabled


func is_enabled() -> bool:
	return _debug_enabled


func bind_player(player: Node2D) -> void:
	_player = player
	if _debug_enabled:
		queue_redraw()


func collect_draw_data(scan_root: Node = null) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var root_node := scan_root
	if root_node == null and is_inside_tree():
		root_node = get_tree().root
	if root_node != null:
		var collision_nodes: Array[Node2D] = []
		_collect_collision_nodes(root_node, collision_nodes)
		for collision_node: Node2D in collision_nodes:
			var record: Dictionary = {}
			if collision_node is CollisionShape2D:
				var collision_shape := collision_node as CollisionShape2D
				if collision_shape.disabled or collision_shape.shape == null:
					continue
				record = _record_for_collision_shape(collision_shape)
			elif collision_node is CollisionPolygon2D:
				var collision_polygon := collision_node as CollisionPolygon2D
				if collision_polygon.disabled or collision_polygon.polygon.size() < 2:
					continue
				record = _record_for_collision_polygon(collision_polygon)
			if not record.is_empty():
				records.append(record)
	_append_saber_records(records)
	return records


func color_for_category(category: String) -> Color:
	return CATEGORY_COLORS.get(category, CATEGORY_COLORS[CATEGORY_OTHER]) as Color


func category_for_collision_shape(collision_shape: CollisionShape2D) -> String:
	return _category_for_collision_node(collision_shape)


func category_for_collision_polygon(collision_polygon: CollisionPolygon2D) -> String:
	return _category_for_collision_node(collision_polygon)


func _category_for_collision_node(collision_node: Node2D) -> String:
	var collision_owner := _nearest_collision_object(collision_node)
	var layer := collision_owner.collision_layer if collision_owner != null else 0
	if layer & 32:
		return CATEGORY_HURT
	if layer & LAYER_PLAYER_ATTACK or _ancestor_is_in_group(collision_node, "player_buster"):
		return CATEGORY_BUSTER
	if layer & LAYER_HAZARD:
		return CATEGORY_HAZARD
	if layer & LAYER_PLAYER:
		return CATEGORY_PLAYER
	if layer & LAYER_DAMAGEABLE:
		return CATEGORY_DAMAGEABLE
	if layer & LAYER_WORLD:
		return CATEGORY_WORLD
	if _ancestor_is_in_group(collision_node, "player"):
		return CATEGORY_PLAYER
	if _ancestor_is_in_group(collision_node, "damageable"):
		return CATEGORY_DAMAGEABLE
	if _ancestor_is_in_group(collision_node, "hazard") or _ancestor_is_in_group(collision_node, "scrap_projectile"):
		return CATEGORY_HAZARD
	return CATEGORY_OTHER


func _draw() -> void:
	if not _debug_enabled:
		return
	for record: Dictionary in collect_draw_data():
		_draw_record(record)


func _draw_record(record: Dictionary) -> void:
	var points: PackedVector2Array = record.get("points", PackedVector2Array()) as PackedVector2Array
	if points.size() < 2:
		return
	var color: Color = record.get("color", CATEGORY_COLORS[CATEGORY_OTHER]) as Color
	if bool(record.get("closed", false)):
		if bool(record.get("filled", true)) and points.size() >= 3:
			var fill := color
			fill.a = FILL_ALPHA
			draw_colored_polygon(points, fill)
		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, color, OUTLINE_WIDTH, false)
		return
	if String(record.get("shape_type", "")) == "concave":
		for point_index in range(0, points.size() - 1, 2):
			draw_line(points[point_index], points[point_index + 1], color, OUTLINE_WIDTH, false)
		return
	draw_polyline(points, color, OUTLINE_WIDTH, false)


func _collect_collision_nodes(node: Node, output: Array[Node2D]) -> void:
	if node is CollisionShape2D or node is CollisionPolygon2D:
		output.append(node as Node2D)
	for child: Node in node.get_children():
		_collect_collision_nodes(child, output)


func _record_for_collision_shape(collision_shape: CollisionShape2D) -> Dictionary:
	var shape := collision_shape.shape
	var local_points := _points_for_shape(shape)
	if local_points.is_empty():
		return {}
	var relative_transform := get_global_transform_with_canvas().affine_inverse() * collision_shape.get_global_transform_with_canvas()
	var points := PackedVector2Array()
	points.resize(local_points.size())
	for point_index in local_points.size():
		points[point_index] = relative_transform * local_points[point_index]
	var category := category_for_collision_shape(collision_shape)
	var collision_owner := _nearest_collision_object(collision_shape)
	return {
		"category": category,
		"color": color_for_category(category),
		"shape_type": _shape_type_name(shape),
		"points": points,
		"closed": not (shape is SegmentShape2D or shape is ConcavePolygonShape2D),
		"filled": not (shape is SegmentShape2D or shape is ConcavePolygonShape2D),
		"layer": collision_owner.collision_layer if collision_owner != null else 0,
		"source": collision_shape,
		"source_instance_id": collision_shape.get_instance_id(),
	}


func _record_for_collision_polygon(collision_polygon: CollisionPolygon2D) -> Dictionary:
	var relative_transform := get_global_transform_with_canvas().affine_inverse() * collision_polygon.get_global_transform_with_canvas()
	var source_points := collision_polygon.polygon
	var points := PackedVector2Array()
	points.resize(source_points.size())
	for point_index in source_points.size():
		points[point_index] = relative_transform * source_points[point_index]
	var category := category_for_collision_polygon(collision_polygon)
	var collision_owner := _nearest_collision_object(collision_polygon)
	var is_solid := collision_polygon.build_mode == CollisionPolygon2D.BUILD_SOLIDS
	return {
		"category": category,
		"color": color_for_category(category),
		"shape_type": "collision_polygon_solid" if is_solid else "collision_polygon_segments",
		"points": points,
		"closed": true,
		"filled": is_solid,
		"layer": collision_owner.collision_layer if collision_owner != null else 0,
		"source": collision_polygon,
		"source_instance_id": collision_polygon.get_instance_id(),
	}


func _append_saber_records(records: Array[Dictionary]) -> void:
	if not is_instance_valid(_player) or not _player.has_method("current_saber_hitboxes_local"):
		return
	var boxes_variant: Variant = _player.call("current_saber_hitboxes_local")
	if not boxes_variant is Array:
		return
	var player_to_overlay := get_global_transform_with_canvas().affine_inverse() * _player.get_global_transform_with_canvas()
	for box_variant: Variant in boxes_variant as Array:
		if not box_variant is Dictionary:
			continue
		var box := box_variant as Dictionary
		var size: Vector2 = box.get("size", Vector2.ZERO) as Vector2
		if size.x <= 0.0 or size.y <= 0.0:
			continue
		var center: Vector2 = box.get("center", Vector2.ZERO) as Vector2
		var half_size := size * 0.5
		var local_points := PackedVector2Array([
			center + Vector2(-half_size.x, -half_size.y),
			center + Vector2(half_size.x, -half_size.y),
			center + Vector2(half_size.x, half_size.y),
			center + Vector2(-half_size.x, half_size.y),
		])
		var points := PackedVector2Array()
		points.resize(local_points.size())
		for point_index in local_points.size():
			points[point_index] = player_to_overlay * local_points[point_index]
		records.append({
			"category": CATEGORY_SABER,
			"color": color_for_category(CATEGORY_SABER),
			"shape_type": "rectangle",
			"points": points,
			"closed": true,
			"filled": true,
			"layer": LAYER_PLAYER_ATTACK,
			"source": _player,
			"source_instance_id": _player.get_instance_id(),
			"synthetic": true,
		})


func _points_for_shape(shape: Shape2D) -> PackedVector2Array:
	if shape is RectangleShape2D:
		var half_size := (shape as RectangleShape2D).size * 0.5
		return PackedVector2Array([
			Vector2(-half_size.x, -half_size.y),
			Vector2(half_size.x, -half_size.y),
			Vector2(half_size.x, half_size.y),
			Vector2(-half_size.x, half_size.y),
		])
	if shape is CircleShape2D:
		return _circle_points((shape as CircleShape2D).radius)
	if shape is CapsuleShape2D:
		return _capsule_points(shape as CapsuleShape2D)
	if shape is ConvexPolygonShape2D:
		return (shape as ConvexPolygonShape2D).points
	if shape is SegmentShape2D:
		var segment := shape as SegmentShape2D
		return PackedVector2Array([segment.a, segment.b])
	if shape is ConcavePolygonShape2D:
		return (shape as ConcavePolygonShape2D).segments
	return PackedVector2Array()


func _circle_points(radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point_index in CURVE_SEGMENTS:
		var angle := TAU * float(point_index) / float(CURVE_SEGMENTS)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


func _capsule_points(capsule: CapsuleShape2D) -> PackedVector2Array:
	var radius := capsule.radius
	var cap_offset := maxf(0.0, capsule.height * 0.5 - radius)
	var points := PackedVector2Array()
	for point_index in CURVE_SEGMENTS:
		var angle := TAU * float(point_index) / float(CURVE_SEGMENTS)
		var direction := Vector2(cos(angle), sin(angle))
		var y_offset := cap_offset if direction.y >= 0.0 else -cap_offset
		points.append(direction * radius + Vector2(0.0, y_offset))
	return points


func _shape_type_name(shape: Shape2D) -> String:
	if shape is RectangleShape2D:
		return "rectangle"
	if shape is CircleShape2D:
		return "circle"
	if shape is CapsuleShape2D:
		return "capsule"
	if shape is ConvexPolygonShape2D:
		return "convex"
	if shape is SegmentShape2D:
		return "segment"
	if shape is ConcavePolygonShape2D:
		return "concave"
	return "unsupported"


func _nearest_collision_object(node: Node) -> CollisionObject2D:
	var current := node.get_parent()
	while current != null:
		if current is CollisionObject2D:
			return current as CollisionObject2D
		current = current.get_parent()
	return null


func _ancestor_is_in_group(node: Node, group_name: StringName) -> bool:
	var current: Node = node
	while current != null:
		if current.is_in_group(group_name):
			return true
		current = current.get_parent()
	return false
