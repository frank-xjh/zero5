class_name PatrolEnemy
extends CharacterBody2D

signal damaged(current: int, maximum: int, kind: String)
signal defeated(enemy: PatrolEnemy)
signal contact_damage_dealt(target: Node2D, amount: int)

@export_range(1, 64, 1) var max_hp := 6
@export var move_speed := 36.0
@export var patrol_distance := 48.0
@export var gravity := 900.0
@export var max_fall_speed := 420.0
@export var initial_direction := -1
@export_range(1, 16, 1) var contact_damage := 2
@export var body_size := Vector2(16, 20)
@export var contact_size := Vector2(20, 22)
@export_range(1, 120, 1) var defeat_duration_ticks := 18

var hp := 0
var direction := -1
var last_hit := "-"
var flash_ticks := 0
var defeat_ticks := 0
var patrol_origin_x := 0.0
var dead := false

var _body_collision: CollisionShape2D
var _contact_area: Area2D
var _contact_collision: CollisionShape2D
var _floor_probe: RayCast2D


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.ENEMY
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 8
	collision_mask = 1
	floor_snap_length = 2.0
	floor_max_angle = deg_to_rad(48.0)
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

	hp = max_hp
	direction = 1 if initial_direction >= 0 else -1
	patrol_origin_x = global_position.x

	var body_shape := RectangleShape2D.new()
	body_shape.size = body_size
	_body_collision = CollisionShape2D.new()
	_body_collision.shape = body_shape
	add_child(_body_collision)

	_contact_area = Area2D.new()
	_contact_area.collision_layer = 16
	_contact_area.collision_mask = 2
	_contact_area.monitoring = true
	_contact_area.monitorable = false
	var contact_shape := RectangleShape2D.new()
	contact_shape.size = contact_size
	_contact_collision = CollisionShape2D.new()
	_contact_collision.shape = contact_shape
	_contact_area.add_child(_contact_collision)
	_contact_area.body_entered.connect(_on_contact_body_entered)
	add_child(_contact_area)

	_floor_probe = RayCast2D.new()
	_floor_probe.enabled = true
	_floor_probe.collision_mask = 1
	_floor_probe.exclude_parent = true
	add_child(_floor_probe)
	_update_floor_probe()

	add_to_group("enemy")
	add_to_group("damageable")
	queue_redraw()


func _physics_process(delta: float) -> void:
	flash_ticks = maxi(0, flash_ticks - 1)
	if dead:
		defeat_ticks -= 1
		queue_redraw()
		if defeat_ticks <= 0:
			queue_free()
		return
	for body in _contact_area.get_overlapping_bodies():
		if body is FeelPlayer and body.invulnerable_ticks == 0:
			_on_contact_body_entered(body)


	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	if patrol_distance > 0.0:
		var offset := global_position.x - patrol_origin_x
		if (direction < 0 and offset <= -patrol_distance) or (direction > 0 and offset >= patrol_distance):
			_turn_around()

	_update_floor_probe()
	_floor_probe.force_raycast_update()
	if is_on_floor() and not _floor_probe.is_colliding():
		_turn_around()

	velocity.x = float(direction) * move_speed
	move_and_slide()
	if is_on_wall():
		_turn_around()
	queue_redraw()


func take_damage(amount: int, _source_position: Vector2, kind: String = "hit") -> void:
	if dead or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	last_hit = kind
	flash_ticks = 5
	damaged.emit(hp, max_hp, kind)
	if hp == 0:
		_begin_defeat()
	queue_redraw()


func _begin_defeat() -> void:
	dead = true
	defeat_ticks = defeat_duration_ticks
	velocity = Vector2.ZERO
	_body_collision.set_deferred("disabled", true)
	_contact_collision.set_deferred("disabled", true)
	_contact_area.set_deferred("monitoring", false)
	defeated.emit(self)


func _turn_around() -> void:
	direction *= -1
	velocity.x = float(direction) * move_speed
	_update_floor_probe()


func _update_floor_probe() -> void:
	if not is_instance_valid(_floor_probe):
		return
	_floor_probe.position = Vector2(float(direction) * (body_size.x * 0.5 + 2.0), 0)
	_floor_probe.target_position = Vector2(0, body_size.y * 0.5 + 5.0)


func _on_contact_body_entered(body: Node2D) -> void:
	if dead or not body.has_method("take_damage"):
		return
	body.call("take_damage", contact_damage, global_position, "enemy_contact")
	contact_damage_dealt.emit(body, contact_damage)


func _draw() -> void:
	if dead:
		var elapsed := float(defeat_duration_ticks - defeat_ticks)
		for particle_index in 6:
			var angle := TAU * float(particle_index) / 6.0
			var point := Vector2(cos(angle), sin(angle)) * elapsed * 0.45
			draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), Color(0.98, 0.53, 0.16), true)
		return

	var flash := flash_ticks > 0 and flash_ticks % 2 == 1
	var shell := Color(1.0, 0.91, 0.62) if flash else Color(0.51, 0.25, 0.33)
	var armor := Color(0.80, 0.20, 0.23)
	var dark := Color(0.045, 0.058, 0.078)
	var eye := Color(0.42, 0.98, 0.76)
	var step := 1.0 if Engine.get_physics_frames() % 8 < 4 else -1.0

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(direction), 1.0))
	draw_rect(Rect2(-8, -10, 16, 5), armor, true)
	draw_rect(Rect2(-9, -6, 18, 11), dark, true)
	draw_rect(Rect2(-6, -5, 12, 8), shell, true)
	draw_rect(Rect2(2, -4, 6, 3), eye, true)
	draw_rect(Rect2(-7, 4, 5, 6), armor, true)
	draw_rect(Rect2(2, 4, 5, 6), armor, true)
	draw_rect(Rect2(-9 + step, 9, 7, 3), dark, true)
	draw_rect(Rect2(2 - step, 9, 7, 3), dark, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

