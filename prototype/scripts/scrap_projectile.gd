class_name ScrapProjectile
extends Area2D

signal struck(target: Node2D)

@export var velocity := Vector2(120.0, -40.0)
@export var projectile_gravity := 220.0
@export_range(1, 8, 1) var damage := 2
@export_range(1, 300, 1) var life_ticks := 150
@export var collision_size := Vector2(8, 8)

var _spent := false
var _age_ticks := 0
var _collision: CollisionShape2D


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.PROJECTILE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 16
	collision_mask = 1 | 2
	monitoring = true
	monitorable = true

	var shape := RectangleShape2D.new()
	shape.size = collision_size
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	body_entered.connect(_on_body_entered)
	add_to_group("scrap_projectile")
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _spent:
		return
	global_position += velocity * delta
	velocity.y += projectile_gravity * delta
	_age_ticks += 1
	if _age_ticks >= life_ticks:
		_expire()
		return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	if body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, "scrap_debris")
	struck.emit(body)
	_expire()


func _expire() -> void:
	if _spent:
		return
	_spent = true
	set_deferred("monitoring", false)
	if is_instance_valid(_collision):
		_collision.set_deferred("disabled", true)
	queue_free()


func _draw() -> void:
	var angle := float(_age_ticks % 16) * TAU / 16.0
	draw_set_transform(Vector2.ZERO, angle, Vector2.ONE)
	draw_rect(Rect2(-4, -4, 8, 8), Color(0.12, 0.15, 0.18), true)
	draw_rect(Rect2(-3, -3, 5, 5), Color(0.56, 0.31, 0.26), true)
	draw_rect(Rect2(-2, -3, 3, 2), Color(0.92, 0.64, 0.22), true)
	draw_rect(Rect2(2, 1, 3, 2), Color(0.25, 0.82, 0.72), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
