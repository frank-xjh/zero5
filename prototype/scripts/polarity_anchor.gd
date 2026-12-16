class_name PolarityAnchor
extends AnimatableBody2D

signal settled(anchor: PolarityAnchor, polarity: int)

const POLARITY_BLUE := -1
const POLARITY_RED := 1

@export var red_target_offset := Vector2(-48, 0)
@export var blue_target_offset := Vector2(48, 0)
@export_range(1.0, 600.0, 1.0, "or_greater") var move_speed := 96.0
@export var platform_size := Vector2(48, 12)
@export var starting_polarity := POLARITY_RED
@export var snap_to_start := true

var polarity := POLARITY_RED
var origin_position := Vector2.ZERO

var _target_position := Vector2.ZERO
var _moving := false
var _settled_emitted := true
var _collision: CollisionShape2D


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.PLATFORM
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true

	origin_position = position
	polarity = _normalized_polarity(starting_polarity)
	_target_position = _position_for_polarity(polarity)
	if snap_to_start:
		position = _target_position
	else:
		_moving = not position.is_equal_approx(_target_position)
		_settled_emitted = not _moving

	var shape := RectangleShape2D.new()
	shape.size = platform_size
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	add_to_group("polarity_anchor")
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _moving:
		return

	position = position.move_toward(_target_position, move_speed * delta)
	if position.is_equal_approx(_target_position):
		position = _target_position
		_moving = false
		if not _settled_emitted:
			_settled_emitted = true
			settled.emit(self, polarity)
	queue_redraw()


func set_polarity(value: int) -> bool:
	if value == 0:
		return false
	var next_polarity := _normalized_polarity(value)
	if next_polarity == polarity and (not is_node_ready() or _moving or position.is_equal_approx(_target_position)):
		return false

	polarity = next_polarity
	if is_node_ready():
		_target_position = _position_for_polarity(polarity)
		_moving = not position.is_equal_approx(_target_position)
		_settled_emitted = not _moving
	queue_redraw()
	return true


func target_position() -> Vector2:
	return _target_position


func is_settled() -> bool:
	return not _moving


func _normalized_polarity(value: int) -> int:
	return POLARITY_RED if value > 0 else POLARITY_BLUE


func _position_for_polarity(value: int) -> Vector2:
	return origin_position + (red_target_offset if value == POLARITY_RED else blue_target_offset)


func _draw() -> void:
	var half := platform_size * 0.5
	var dark := Color(0.035, 0.047, 0.063)
	var shell := Color(0.29, 0.35, 0.40)
	var polarity_color := Color(0.96, 0.24, 0.20) if polarity == POLARITY_RED else Color(0.15, 0.58, 0.96)
	var pulse := 0.55 if _moving else 1.0

	draw_rect(Rect2(-half, platform_size), dark, true)
	draw_rect(Rect2(-half + Vector2(2, 2), platform_size - Vector2(4, 4)), shell, true)
	draw_rect(Rect2(-half.x + 4, -half.y + 2, maxf(1.0, platform_size.x - 8), 2), polarity_color * Color(1, 1, 1, pulse), true)
	for bolt_x in [-half.x + 5, half.x - 7]:
		draw_rect(Rect2(bolt_x, half.y - 4, 2, 2), polarity_color, true)

