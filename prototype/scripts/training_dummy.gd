class_name TrainingDummy
extends StaticBody2D

signal status_changed(current: int, maximum: int, last_hit: String)

const MAX_HP := 12

var hp := MAX_HP
var flash_ticks := 0
var reboot_ticks := 0
var last_hit := "-"
var _collision: CollisionShape2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 26)
	_collision = CollisionShape2D.new()
	_collision.shape = shape
	add_child(_collision)
	add_to_group("damageable")
	queue_redraw()


func _physics_process(_delta: float) -> void:
	flash_ticks = maxi(0, flash_ticks - 1)
	if reboot_ticks > 0:
		reboot_ticks -= 1
		if reboot_ticks == 0:
			hp = MAX_HP
			last_hit = "-"
			_collision.set_deferred("disabled", false)
			status_changed.emit(hp, MAX_HP, last_hit)
	queue_redraw()


func take_damage(amount: int, _source_position: Vector2, kind: String = "hit") -> void:
	if reboot_ticks > 0:
		return
	hp = maxi(0, hp - amount)
	last_hit = kind
	flash_ticks = 5
	status_changed.emit(hp, MAX_HP, last_hit)
	if hp == 0:
		reboot_ticks = 48
		_collision.set_deferred("disabled", true)
	queue_redraw()


func _draw() -> void:
	if reboot_ticks > 0:
		for index in 6:
			var angle := TAU * float(index) / 6.0
			var distance := float(48 - reboot_ticks) * 0.15
			var point := Vector2(cos(angle), sin(angle)) * distance
			draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), Color(0.97, 0.72, 0.18), true)
		return
	var flash := flash_ticks > 0 and flash_ticks % 2 == 1
	var shell := Color(1.0, 0.91, 0.55) if flash else Color(0.36, 0.42, 0.49)
	var dark := Color(0.07, 0.09, 0.12)
	var warning := Color(0.97, 0.58, 0.12)
	draw_rect(Rect2(-7, -13, 14, 5), shell, true)
	draw_rect(Rect2(-9, -9, 18, 12), dark, true)
	draw_rect(Rect2(-6, -7, 12, 8), shell, true)
	draw_rect(Rect2(-4, -5, 8, 4), Color(0.08, 0.75, 0.69), true)
	draw_rect(Rect2(-8, 3, 16, 4), warning, true)
	draw_rect(Rect2(-6, 7, 5, 7), shell, true)
	draw_rect(Rect2(1, 7, 5, 7), shell, true)
	draw_rect(Rect2(-9, 12, 8, 3), dark, true)
	draw_rect(Rect2(1, 12, 8, 3), dark, true)

