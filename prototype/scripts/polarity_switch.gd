class_name PolaritySwitch
extends StaticBody2D

signal polarity_requested(polarity: int)

const POLARITY_BLUE := -1
const POLARITY_RED := 1

@export var body_size := Vector2(18, 28)
@export var starting_polarity := POLARITY_RED
@export_range(1, 120, 1) var cooldown_ticks := 12

var polarity := POLARITY_RED
var cooldown_remaining_ticks := 0
var flash_ticks := 0
var last_hit := "-"

var _collision: CollisionShape2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 8
	collision_mask = 0
	polarity = _normalized_polarity(starting_polarity)

	var shape := RectangleShape2D.new()
	shape.size = body_size
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	add_to_group("damageable")
	add_to_group("polarity_switch")
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if cooldown_remaining_ticks > 0:
		cooldown_remaining_ticks -= 1
	if flash_ticks > 0:
		flash_ticks -= 1
	queue_redraw()


func take_damage(amount: int, _source_position: Vector2, kind: String = "hit") -> void:
	if amount <= 0 or not can_trigger():
		return
	last_hit = kind
	flash_ticks = 4
	cooldown_remaining_ticks = cooldown_ticks
	polarity *= -1
	polarity_requested.emit(polarity)
	queue_redraw()


func set_polarity(value: int, emit_request := false) -> bool:
	if value == 0:
		return false
	var next_polarity := _normalized_polarity(value)
	if next_polarity == polarity:
		return false
	polarity = next_polarity
	if emit_request:
		polarity_requested.emit(polarity)
	queue_redraw()
	return true


func can_trigger() -> bool:
	return cooldown_remaining_ticks == 0


func is_red() -> bool:
	return polarity == POLARITY_RED


func _normalized_polarity(value: int) -> int:
	return POLARITY_RED if value > 0 else POLARITY_BLUE


func _draw() -> void:
	var half := body_size * 0.5
	var dark := Color(0.035, 0.047, 0.063)
	var shell := Color(0.31, 0.36, 0.42)
	var state_color := Color(0.96, 0.24, 0.20) if is_red() else Color(0.15, 0.58, 0.96)
	if flash_ticks > 0 and flash_ticks % 2 == 0:
		state_color = Color(1.0, 0.94, 0.62)
	elif not can_trigger():
		state_color = state_color.darkened(0.38)

	draw_rect(Rect2(-half - Vector2(2, 2), body_size + Vector2(4, 4)), dark, true)
	draw_rect(Rect2(-half, body_size), shell, true)
	draw_rect(Rect2(-half.x + 3, -half.y + 3, maxf(1.0, body_size.x - 6), maxf(1.0, body_size.y - 6)), state_color, true)
	draw_rect(Rect2(-half.x + 5, -half.y + 5, maxf(1.0, body_size.x - 10), maxf(1.0, body_size.y - 10)), dark, true)

	# Red displays a plus pole; blue displays a minus pole.
	draw_rect(Rect2(-4, -1, 8, 2), state_color, true)
	if is_red():
		draw_rect(Rect2(-1, -4, 2, 8), state_color, true)

