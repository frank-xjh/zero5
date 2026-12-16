class_name ScrapBehemoth
extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal armor_changed(current: int, maximum: int)
signal defeated(boss: ScrapBehemoth)
signal state_changed(state_name: String)
signal contact_damage_dealt(target: Node2D, amount: int)

const SCRAP_PROJECTILE := preload("res://scripts/scrap_projectile.gd")
const MAX_HP := 32
const MAX_ARMOR_PLATES := 4

enum State {
	STALK,
	WINDUP,
	CHARGE,
	RECOVER,
	DEBRIS_VOLLEY,
}

@export var player_target_path: NodePath
@export var auto_find_player := true
@export var arena_bounds := Vector2(-112.0, 112.0)
@export var arena_bounds_are_offsets := true
@export var gravity := 900.0
@export var max_fall_speed := 420.0
@export var stalk_speed := 32.0
@export var charge_speed := 190.0
@export_range(1, 600, 1) var stalk_duration_ticks := 90
@export_range(1, 600, 1) var windup_duration_ticks := 24
@export_range(1, 600, 1) var charge_duration_ticks := 42
@export_range(1, 600, 1) var recover_duration_ticks := 30
@export_range(1, 12, 1) var volley_shot_count := 3
@export_range(1, 120, 1) var volley_shot_interval_ticks := 12
@export_range(0, 180, 1) var volley_end_lag_ticks := 18
@export var projectile_speed := 145.0
@export var projectile_gravity := 220.0
@export_range(0, 300, 1) var polarity_cooldown_ticks := 45
@export_range(1, 16, 1) var contact_damage := 3
@export_range(1, 180, 1) var defeat_duration_ticks := 48
@export var body_size := Vector2(44, 28)
@export var contact_size := Vector2(48, 30)

var hp := MAX_HP
var armor_plates := MAX_ARMOR_PLATES
var current_state: State = State.STALK
var state_ticks := 0
var facing := -1
var dead := false
var flash_ticks := 0
var polarity_cooldown_remaining := 0
var last_polarity := 0
var last_hit := "-"
var defeat_ticks := 0
var player_target: Node2D

var _arena_left := 0.0
var _arena_right := 0.0
var _charge_direction := -1
var _volley_shots_fired := 0
var _body_collision: CollisionShape2D
var _contact_area: Area2D
var _contact_collision: CollisionShape2D


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.ENEMY
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 8
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_snap_length = 2.0
	floor_max_angle = deg_to_rad(48.0)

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

	_configure_world_arena()
	_resolve_player_target()
	add_to_group("enemy")
	add_to_group("boss")
	add_to_group("damageable")
	_enter_state(State.STALK)
	queue_redraw()


func _physics_process(delta: float) -> void:
	flash_ticks = maxi(0, flash_ticks - 1)
	polarity_cooldown_remaining = maxi(0, polarity_cooldown_remaining - 1)
	if dead:
		defeat_ticks -= 1
		queue_redraw()
		if defeat_ticks <= 0:
			queue_free()
		return
	for body in _contact_area.get_overlapping_bodies():
		if body is FeelPlayer and body.invulnerable_ticks == 0:
			_on_contact_body_entered(body)


	if not is_instance_valid(player_target) and auto_find_player:
		_resolve_player_target()
	state_ticks += 1
	_tick_state()
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	_apply_arena_bounds()
	queue_redraw()


func set_player_target(target: Node2D) -> void:
	player_target = target


func configure_arena(left: float, right: float, bounds_are_offsets := false) -> void:
	arena_bounds = Vector2(left, right)
	arena_bounds_are_offsets = bounds_are_offsets
	if is_inside_tree():
		_configure_world_arena()


func get_state_name() -> String:
	return _state_name(current_state)


func take_damage(amount: int, _source_position: Vector2, kind: String = "hit") -> void:
	if dead or amount <= 0 or not _is_player_weapon(kind):
		return
	hp = maxi(0, hp - amount)
	last_hit = kind
	flash_ticks = 5
	health_changed.emit(hp, MAX_HP)
	if hp == 0:
		_begin_defeat()
	queue_redraw()


func apply_polarity(polarity: int) -> bool:
	if dead or armor_plates <= 0 or polarity_cooldown_remaining > 0:
		return false
	if polarity != -1 and polarity != 1:
		return false
	last_polarity = polarity
	armor_plates -= 1
	polarity_cooldown_remaining = polarity_cooldown_ticks
	flash_ticks = 7
	armor_changed.emit(armor_plates, MAX_ARMOR_PLATES)
	if current_state == State.CHARGE:
		_enter_state(State.RECOVER)
	queue_redraw()
	return true


func _is_player_weapon(kind: String) -> bool:
	var weapon := kind.to_lower()
	return weapon.begins_with("buster") or weapon.begins_with("saber") or weapon.begins_with("charge")


func _resolve_player_target() -> void:
	if not player_target_path.is_empty():
		var target := get_node_or_null(player_target_path) as Node2D
		if is_instance_valid(target):
			player_target = target
			return
	if auto_find_player:
		player_target = get_tree().get_first_node_in_group("player") as Node2D


func _configure_world_arena() -> void:
	var left := minf(arena_bounds.x, arena_bounds.y)
	var right := maxf(arena_bounds.x, arena_bounds.y)
	if arena_bounds_are_offsets:
		_arena_left = global_position.x + left
		_arena_right = global_position.x + right
	else:
		_arena_left = left
		_arena_right = right


func _tick_state() -> void:
	match current_state:
		State.STALK:
			_tick_stalk()
		State.WINDUP:
			_tick_windup()
		State.CHARGE:
			_tick_charge()
		State.RECOVER:
			_tick_recover()
		State.DEBRIS_VOLLEY:
			_tick_debris_volley()


func _tick_stalk() -> void:
	_face_target()
	velocity.x = float(facing) * stalk_speed
	if state_ticks >= stalk_duration_ticks:
		_enter_state(State.WINDUP)


func _tick_windup() -> void:
	_face_target()
	velocity.x = move_toward(velocity.x, 0.0, maxf(8.0, charge_speed / 8.0))
	if state_ticks >= windup_duration_ticks:
		_charge_direction = facing
		_enter_state(State.CHARGE)


func _tick_charge() -> void:
	velocity.x = float(_charge_direction) * charge_speed
	if state_ticks >= charge_duration_ticks or (state_ticks > 1 and is_on_wall()):
		_enter_state(State.RECOVER)


func _tick_recover() -> void:
	velocity.x = move_toward(velocity.x, 0.0, maxf(8.0, charge_speed / 6.0))
	if state_ticks >= recover_duration_ticks:
		_enter_state(State.DEBRIS_VOLLEY)


func _tick_debris_volley() -> void:
	velocity.x = move_toward(velocity.x, 0.0, maxf(8.0, charge_speed / 6.0))
	if _volley_shots_fired < volley_shot_count:
		var shot_tick := 1 + _volley_shots_fired * volley_shot_interval_ticks
		if state_ticks >= shot_tick:
			_spawn_debris(_volley_shots_fired)
			_volley_shots_fired += 1
	var volley_duration := 1 + (volley_shot_count - 1) * volley_shot_interval_ticks + volley_end_lag_ticks
	if _volley_shots_fired >= volley_shot_count and state_ticks >= volley_duration:
		_enter_state(State.STALK)


func _enter_state(next_state: State) -> void:
	current_state = next_state
	state_ticks = 0
	if current_state == State.DEBRIS_VOLLEY:
		_volley_shots_fired = 0
	state_changed.emit(_state_name(current_state))


func _state_name(value: State) -> String:
	match value:
		State.STALK:
			return "stalk"
		State.WINDUP:
			return "windup"
		State.CHARGE:
			return "charge"
		State.RECOVER:
			return "recover"
		State.DEBRIS_VOLLEY:
			return "debris_volley"
	return "unknown"


func _face_target() -> void:
	if not is_instance_valid(player_target):
		return
	var difference := player_target.global_position.x - global_position.x
	if not is_zero_approx(difference):
		facing = 1 if difference > 0.0 else -1


func _apply_arena_bounds() -> void:
	var clamped_x := clampf(global_position.x, _arena_left, _arena_right)
	var hit_bound := not is_equal_approx(clamped_x, global_position.x)
	global_position.x = clamped_x
	if not hit_bound:
		return
	if current_state == State.CHARGE:
		_enter_state(State.RECOVER)
	else:
		facing *= -1
	velocity.x = 0.0


func _spawn_debris(shot_index: int) -> void:
	var projectile_parent := get_parent()
	if not is_instance_valid(projectile_parent):
		return
	var projectile := SCRAP_PROJECTILE.new() as ScrapProjectile
	projectile.projectile_gravity = projectile_gravity
	projectile_parent.add_child(projectile)
	projectile.global_position = global_position + Vector2(float(facing) * 22.0, -8.0)

	var aim := Vector2(float(facing), -0.25)
	if is_instance_valid(player_target):
		aim = player_target.global_position + Vector2(0.0, -5.0) - projectile.global_position
	if aim.is_zero_approx():
		aim = Vector2(float(facing), -0.25)
	var center := (float(volley_shot_count) - 1.0) * 0.5
	var spread := (float(shot_index) - center) * 0.12
	projectile.velocity = aim.normalized().rotated(spread) * projectile_speed


func _on_contact_body_entered(body: Node2D) -> void:
	if dead or not body.has_method("take_damage"):
		return
	body.call("take_damage", contact_damage, global_position, "boss_contact")
	contact_damage_dealt.emit(body, contact_damage)


func _begin_defeat() -> void:
	dead = true
	defeat_ticks = defeat_duration_ticks
	velocity = Vector2.ZERO
	_body_collision.set_deferred("disabled", true)
	_contact_collision.set_deferred("disabled", true)
	_contact_area.set_deferred("monitoring", false)
	defeated.emit(self)


func _draw() -> void:
	if dead:
		_draw_defeat()
		return

	var flash := flash_ticks > 0 and flash_ticks % 2 == 1
	var dark := Color(0.055, 0.07, 0.08)
	var iron := Color(0.82, 0.85, 0.78) if flash else Color(0.34, 0.39, 0.40)
	var rust := Color(0.92, 0.73, 0.40) if flash else Color(0.57, 0.25, 0.22)
	var warning := Color(0.95, 0.38, 0.18)
	var energy := Color(0.20, 0.90, 0.76)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(facing), 1.0))
	# Low, wide silhouette keeps the charge telegraph readable at GBA scale.
	draw_rect(Rect2(-20, -11, 37, 20), dark, true)
	draw_rect(Rect2(-17, -9, 30, 15), rust, true)
	draw_rect(Rect2(10, -7, 13, 12), dark, true)
	draw_rect(Rect2(12, -5, 10, 7), iron, true)
	draw_rect(Rect2(18, -4, 4, 3), energy, true)
	draw_rect(Rect2(18, 2, 8, 3), iron, true)
	draw_rect(Rect2(22, 5, 6, 2), warning, true)

	for plate_index in armor_plates:
		var plate_x := -17.0 + float(plate_index) * 8.0
		draw_rect(Rect2(plate_x, -15, 7, 6), dark, true)
		draw_rect(Rect2(plate_x + 1, -14, 5, 4), iron, true)
		draw_rect(Rect2(plate_x + 2, -14, 2, 1), energy, true)

	var stride := 1.0 if Engine.get_physics_frames() % 10 < 5 else -1.0
	draw_rect(Rect2(-15 + stride, 7, 9, 6), iron, true)
	draw_rect(Rect2(-17 + stride, 12, 12, 3), dark, true)
	draw_rect(Rect2(4 - stride, 7, 9, 6), iron, true)
	draw_rect(Rect2(3 - stride, 12, 12, 3), dark, true)

	if current_state == State.WINDUP:
		var pulse := 2.0 + float(state_ticks % 4)
		draw_arc(Vector2(-18, -2), pulse, 0.0, TAU, 8, warning, 1.0)
	elif current_state == State.CHARGE:
		draw_rect(Rect2(-27, -5, 8, 3), warning, true)
		draw_rect(Rect2(-31, -3, 12, 2), Color(0.96, 0.72, 0.20), true)
	elif current_state == State.DEBRIS_VOLLEY:
		draw_rect(Rect2(19, 1, 8, 5), dark, true)
		draw_rect(Rect2(23, 2, 5, 2), warning, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_defeat() -> void:
	var elapsed := float(defeat_duration_ticks - defeat_ticks)
	for particle_index in 10:
		var angle := TAU * float(particle_index) / 10.0
		var distance := elapsed * (0.35 + float(particle_index % 3) * 0.08)
		var point := Vector2(cos(angle), sin(angle)) * distance
		var color := Color(0.98, 0.75, 0.26) if particle_index % 2 == 0 else Color(0.24, 0.86, 0.73)
		draw_rect(Rect2(point - Vector2(2, 2), Vector2(4, 4)), color, true)
