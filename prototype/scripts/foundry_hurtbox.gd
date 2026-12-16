extends Area2D

# The world body and the damage sensor deliberately use different layers.
# A grounded dash can fit a low tunnel without making the player easier to hit.
var actor: FeelPlayer
var _query := PhysicsShapeQueryParameters2D.new()
var box := RectangleShape2D.new()

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.CONTACT
	actor = get_parent()
	name = "Hurtbox"
	collision_layer = 32
	collision_mask = 16
	monitorable = false
	var sensor := CollisionShape2D.new()
	sensor.shape = box
	add_child(sensor)
	update_pose()
	_query.shape = box
	_query.collision_mask = collision_mask
	_query.collide_with_bodies = false
	_query.collide_with_areas = true

func update_pose() -> void:
	var size := Vector2(13, 27)
	if actor._dash_shape_active:
		size = Vector2(20, 18)
	elif actor.wall_visual_kind == "slide":
		size = Vector2(12, 26)
	elif not actor.is_on_floor():
		size = Vector2(13, 25)
	if box.size != size:
		box.size = size
	position.y = 14 - size.y / 2

func _physics_process(_delta: float) -> void:
	update_pose()
	if actor.death_ticks or actor.invulnerable_ticks:
		return
	# Use the current pose, not last frame's cached Area2D overlaps.
	_query.transform = global_transform
	var hits := get_world_2d().direct_space_state.intersect_shape(_query)
	if hits.size() > 1:
		hits.sort_custom(_before)
	for hit in hits:
		_touch(hit.collider)

func _rank(area: Area2D) -> int:
	return 0 if area.has_meta("furnace") else 1 if area is ScrapProjectile else 2

func _before(a: Dictionary, b: Dictionary) -> bool:
	var first: Area2D = a.collider
	var second: Area2D = b.collider
	if _rank(first) != _rank(second):
		return _rank(first) < _rank(second)
	# Resolve simultaneous impacts by strength, distance, then side, independent
	# of scene insertion order. Identical impacts have the same gameplay result.
	var da := _damage(first)
	var db := _damage(second)
	if da != db:
		return da > db
	var x := first.global_position - global_position
	var y := second.global_position - global_position
	if x.length_squared() != y.length_squared():
		return x.length_squared() < y.length_squared()
	return x < y

func _damage(area: Area2D) -> int:
	return area.damage if area is ScrapProjectile else int(area.get_meta("contact", 0))

func _touch(area: Area2D) -> void:
	if actor.death_ticks or actor.invulnerable_ticks or area.is_queued_for_deletion():
		return
	if area is ScrapProjectile:
		area._on_body_entered(actor)
	elif area.has_meta("contact") and area.get_parent().can_touch():
		actor.take_damage(area.get_meta("contact"), area.global_position, "contact")
	elif area.has_meta("furnace"):
		actor.kill()
