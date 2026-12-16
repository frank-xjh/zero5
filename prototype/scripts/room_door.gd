class_name RoomDoor
extends StaticBody2D

signal opened(door: RoomDoor)
signal closed(door: RoomDoor)
signal state_changed(door: RoomDoor, is_open: bool)

@export var door_size := Vector2(16, 64)
@export var starts_open := false

var is_open := false
var close_pending := false
var _collision: CollisionShape2D


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.PLATFORM
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 1
	collision_mask = 0

	var shape := RectangleShape2D.new()
	shape.size = door_size
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	add_to_group("room_door")

	is_open = starts_open
	_collision.disabled = is_open
	queue_redraw()


func open_door() -> void:
	set_open(true)


func close_door() -> void:
	set_open(false)


func toggle() -> void:
	set_open(not is_open)


func set_open(value: bool) -> void:
	if not value and is_open and _player_in_doorway():
		close_pending = true
		return
	close_pending = false
	if is_open == value:
		return
	is_open = value
	if is_instance_valid(_collision):
		_collision.set_deferred("disabled", is_open)
	if is_open:
		opened.emit(self)
	else:
		closed.emit(self)
	state_changed.emit(self, is_open)
	queue_redraw()


func is_blocking() -> bool:
	return not is_open


func collision_is_disabled() -> bool:
	return not is_instance_valid(_collision) or _collision.disabled


func _draw() -> void:
	var half := door_size * 0.5
	var frame := Color(0.055, 0.075, 0.094)
	var edge := Color(0.25, 0.78, 0.69)
	var panel := Color(0.16, 0.20, 0.26)
	var seam := Color(0.38, 0.16, 0.21)
	var status := Color(0.26, 0.94, 0.66) if is_open else Color(0.96, 0.34, 0.18)

	draw_rect(Rect2(-half - Vector2(3, 3), door_size + Vector2(6, 6)), frame, true)
	draw_rect(Rect2(-half - Vector2(1, 1), door_size + Vector2(2, 2)), edge, false, 1.0)
	if not is_open:
		draw_rect(Rect2(-half, door_size), panel, true)
		draw_rect(Rect2(-half.x, -1, door_size.x, 2), seam, true)
		for panel_y in range(int(-half.y + 7), int(half.y), 12):
			draw_rect(Rect2(-half.x + 3, panel_y, maxf(1.0, door_size.x - 6.0), 2), Color(0.24, 0.29, 0.35), true)
	else:
		draw_rect(Rect2(-half.x, -half.y, door_size.x, 4), panel, true)
		draw_rect(Rect2(-half.x, half.y - 4, door_size.x, 4), panel, true)
	draw_rect(Rect2(half.x + 4, -4, 5, 8), frame, true)
	draw_rect(Rect2(half.x + 5, -2, 3, 4), status, true)



func _physics_process(_delta: float) -> void:
	if close_pending and not _player_in_doorway():
		set_open(false)

func _player_in_doorway() -> bool:
	if not is_inside_tree():
		return false
	for player: Node2D in get_tree().get_nodes_in_group("player"):
		# Include the standing body extents so closure never overlaps its edge.
		if Rect2(-door_size * 0.5, door_size).grow_individual(8, 15, 8, 15).has_point(to_local(player.global_position)):
			return true
	return false
