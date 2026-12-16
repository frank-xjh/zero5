class_name MovingPlatform
extends AnimatableBody2D

@export var travel := Vector2(64, 0)
@export var speed := 40.0
@export var platform_size := Vector2(40, 8)
var _origin := Vector2.ZERO
var _forward := true

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.PLATFORM
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 1
	collision_mask = 0
	_origin = position
	var shape := RectangleShape2D.new()
	shape.size = platform_size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

func _physics_process(delta: float) -> void:
	var target := _origin + travel if _forward else _origin
	position = position.move_toward(target, speed * delta)
	if position.is_equal_approx(target):
		_forward = not _forward

func _draw() -> void:
	draw_rect(Rect2(-platform_size * 0.5, platform_size), Color("688a94"))
	draw_rect(Rect2(-platform_size * 0.5, Vector2(platform_size.x, 2)), Color("f4ca7a"))
