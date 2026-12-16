class_name Checkpoint
extends Area2D

signal activated(checkpoint: Checkpoint, player: Node2D, respawn_position: Vector2)
signal deactivated(checkpoint: Checkpoint)

@export var trigger_size := Vector2(18, 32)
@export var spawn_offset := Vector2.ZERO
@export var one_shot := true

var active := false
var _collision: CollisionShape2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Checkpoints detect Player bodies but do not occupy a gameplay collision layer.
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	var shape := RectangleShape2D.new()
	shape.size = trigger_size
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	body_entered.connect(_on_body_entered)
	add_to_group("checkpoint")
	queue_redraw()


func activate(player: Node2D) -> bool:
	if player is FeelPlayer and player.death_ticks > 0:
		return false
	if active and one_shot:
		return false
	if not player.is_in_group("player") or not _has_property(player, &"spawn_point"):
		return false

	var respawn_position := global_position + spawn_offset
	player.set(&"spawn_point", respawn_position)
	active = true
	activated.emit(self, player, respawn_position)
	queue_redraw()
	return true


func deactivate() -> void:
	if not active:
		return
	active = false
	deactivated.emit(self)
	queue_redraw()


func respawn_position() -> Vector2:
	return global_position + spawn_offset


func _on_body_entered(body: Node2D) -> void:
	activate(body)


func _has_property(target: Object, property_name: StringName) -> bool:
	for property: Dictionary in target.get_property_list():
		if StringName(property.get("name", "")) == property_name:
			return true
	return false


func _draw() -> void:
	var dark := Color(0.035, 0.047, 0.063)
	var shell := Color(0.31, 0.38, 0.45)
	var light := Color(0.25, 0.96, 0.70) if active else Color(0.20, 0.34, 0.36)
	var core := Color(0.82, 1.0, 0.90) if active else Color(0.34, 0.47, 0.48)

	draw_rect(Rect2(-8, 10, 16, 5), dark, true)
	draw_rect(Rect2(-6, 7, 12, 5), shell, true)
	draw_rect(Rect2(-2, -17, 4, 25), shell, true)
	draw_rect(Rect2(-7, -24, 14, 9), dark, true)
	draw_rect(Rect2(-5, -22, 10, 5), light, true)
	draw_rect(Rect2(-2, -21, 4, 3), core, true)
	if active:
		draw_line(Vector2(-9, -27), Vector2(9, -27), Color(0.25, 0.96, 0.70, 0.45), 1.0, false)

