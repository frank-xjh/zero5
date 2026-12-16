class_name OneWayPlatform
extends StaticBody2D

@export var platform_size := Vector2(48, 6)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 1
	collision_mask = 0
	add_to_group("one_way_platform")
	var shape := RectangleShape2D.new()
	shape.size = platform_size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.one_way_collision = true
	collision.one_way_collision_margin = 2
	add_child(collision)

func _draw() -> void:
	draw_rect(Rect2(-platform_size * 0.5, platform_size), Color("425c6d"))
	draw_line(Vector2(-platform_size.x * 0.5, -platform_size.y * 0.5), Vector2(platform_size.x * 0.5, -platform_size.y * 0.5), Color("8be6cb"), 2)
