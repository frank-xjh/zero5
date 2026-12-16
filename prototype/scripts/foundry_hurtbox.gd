extends Area2D

# The world body and the damage sensor deliberately use different layers.
# A grounded dash can fit a low tunnel without making the player easier to hit.
var actor: FeelPlayer
var box := RectangleShape2D.new()

func _ready() -> void:
	actor = get_parent()
	name = "Hurtbox"
	collision_layer = 32
	collision_mask = 16
	monitorable = false
	var sensor := CollisionShape2D.new()
	sensor.shape = box
	add_child(sensor)
	update_pose()
	area_entered.connect(_touch)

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
	if actor.invulnerable_ticks == 0:
		for area in get_overlapping_areas():
			_touch(area)

func _touch(area: Area2D) -> void:
	if actor.death_ticks or actor.invulnerable_ticks or area.is_queued_for_deletion():
		return
	if area is ScrapProjectile:
		area._on_body_entered(actor)
	elif area.has_meta("contact") and area.get_parent().can_touch():
		actor.take_damage(area.get_meta("contact"), area.global_position, "contact")
	elif area.has_meta("furnace"):
		actor.kill()
