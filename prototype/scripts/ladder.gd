class_name ClimbLadder
extends Node2D

@export var height := 80.0
@export var width := 16.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("ladder")
	queue_redraw()

func can_grab(player: Node2D, direction: float) -> bool:
	var local := to_local(player.global_position)
	return absf(local.x) <= width * 0.5 and local.y >= -18 and local.y <= height and (direction > 0 or local.y > -15)

func _draw() -> void:
	for x in [-6, 6]:
		draw_rect(Rect2(x - 1, 0, 2, height), Color("74969b"))
	for y in range(4, int(height), 8):
		draw_line(Vector2(-6, y), Vector2(6, y), Color("b7d4cf"), 2)
