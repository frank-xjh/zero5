class_name FeelBusterShot
extends Area2D

const T := preload("res://scripts/feel_tuning.gd")
const COMBAT_ASSET_LIBRARY := preload("res://scripts/rmz_combat_asset_library.gd")

enum ChargeLevel {
	NORMAL,
	SEMI,
	FULL,
}

const PROFILES := {
	ChargeLevel.NORMAL: {
		"speed": T.BUSTER_NORMAL_SPEED,
		"damage": T.BUSTER_NORMAL_DAMAGE,
		"collision": Vector2(8, 8),
		"flight_motion": "buster_normal",
		"hit_kind": "buster",
	},
	ChargeLevel.SEMI: {
		"speed": T.BUSTER_SEMI_SPEED,
		"damage": T.BUSTER_SEMI_DAMAGE,
		"collision": Vector2(18, 16),
		"spawn_motion": "buster_semi_spawn",
		"flight_motion": "buster_semi_flight",
		"formation_x_track": [0.0, 0.0, 4.0, 4.0, 14.0, 14.0, 22.0, 22.0],
		"formation_exit_x": 25.0,
		"hit_kind": "buster_semi",
	},
	ChargeLevel.FULL: {
		"speed": T.BUSTER_FULL_SPEED,
		"damage": T.BUSTER_FULL_DAMAGE,
		"collision": Vector2(24, 20),
		"spawn_motion": "buster_full_spawn",
		"flight_motion": "buster_full_flight",
		"formation_x_track": [0.0, 0.0, 4.0, 4.0, 12.0, 12.0, 14.0, 14.0],
		"formation_exit_x": 18.0,
		"hit_kind": "buster_full",
	},
}

var direction := 1
var charge_level := ChargeLevel.NORMAL
var damage := -1
var life_ticks := 90
var shooter: Node2D
var launch_kind := "idle"
# Signed Godot-local position of the original RMZ3 projectile entity origin.
var muzzle_offset := Vector2(32, -9)
var combat_assets: RmzCombatAssetLibrary

var phase := "flight"
var visual_tick := 0
var speed := T.BUSTER_NORMAL_SPEED
var hit_kind := "buster"
var using_original_projectile_sprites := false
var _profile: Dictionary = {}
var _collision_shape: RectangleShape2D
var _formation_base_x := 0.0
var _formation_y := 0.0


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.PROJECTILE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 4
	collision_mask = 1 | 8
	monitoring = true
	monitorable = true
	_profile = PROFILES.get(charge_level, PROFILES[ChargeLevel.NORMAL])
	speed = float(_profile["speed"])
	hit_kind = String(_profile["hit_kind"])
	if damage < 0:
		damage = int(_profile["damage"])
	_collision_shape = RectangleShape2D.new()
	_collision_shape.size = _profile["collision"] as Vector2
	var collision := CollisionShape2D.new()
	collision.shape = _collision_shape
	add_child(collision)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	add_to_group("player_buster")
	if combat_assets == null:
		combat_assets = COMBAT_ASSET_LIBRARY.new()
		combat_assets.load_resources()
	using_original_projectile_sprites = combat_assets.available
	phase = "forming" if charge_level > ChargeLevel.NORMAL else "flight"
	if phase == "forming":
		_formation_base_x = global_position.x
		_formation_y = global_position.y
		_sync_formation_position()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if phase == "forming":
		_sync_formation_position()
		visual_tick += 1
		if visual_tick >= T.BUSTER_CHARGE_FORM_TICKS:
			_sync_formation_exit_position()
			phase = "flight"
			visual_tick = 0
	else:
		global_position.x += float(direction) * speed * delta
		visual_tick += 1
	life_ticks -= 1
	if life_ticks <= 0:
		queue_free()
	queue_redraw()


func _sync_formation_position() -> void:
	if launch_kind != "wall" and is_instance_valid(shooter):
		_formation_base_x = shooter.global_position.x + muzzle_offset.x
	var track: Array = _profile.get("formation_x_track", []) as Array
	var spread := float(track[clampi(visual_tick, 0, track.size() - 1)]) if not track.is_empty() else 0.0
	global_position = Vector2(_formation_base_x + float(direction) * spread, _formation_y)


func _sync_formation_exit_position() -> void:
	if launch_kind != "wall" and is_instance_valid(shooter):
		_formation_base_x = shooter.global_position.x + muzzle_offset.x
	global_position = Vector2(
		_formation_base_x + float(direction) * float(_profile.get("formation_exit_x", 0.0)),
		_formation_y
	)


func _on_body_entered(body: Node) -> void:
	_hit(body)


func _on_area_entered(area: Area2D) -> void:
	_hit(area)


func _hit(target: Node) -> void:
	if target.has_method("take_damage"):
		target.call("take_damage", damage, global_position, hit_kind)
	queue_free()


func collision_size() -> Vector2:
	return _collision_shape.size if _collision_shape != null else Vector2.ZERO


func current_motion_id() -> String:
	if phase == "forming":
		return String(_profile.get("spawn_motion", ""))
	return String(_profile.get("flight_motion", ""))


func current_pose_data() -> Dictionary:
	if combat_assets == null or not combat_assets.available:
		return {}
	return combat_assets.pose_data(current_motion_id(), visual_tick)


func _draw() -> void:
	var pose_data := current_pose_data()
	var texture := pose_data.get("texture") as Texture2D
	if texture != null:
		var pivot: Vector2i = pose_data.get("pivot", Vector2i(48, 32)) as Vector2i
		var source_facing := int(pose_data.get("source_facing", -1))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(direction * source_facing), 1.0))
		draw_texture(texture, -Vector2(pivot))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var fallback_size := collision_size()
	draw_rect(Rect2(-fallback_size * 0.5, fallback_size), Color(0.28, 0.92, 0.89), true)
