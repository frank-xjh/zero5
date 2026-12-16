extends PatrolEnemy

# Grounded idle shots run 24 px above the floor. Keep the contact box low.
const Rules := preload("res://scripts/runtime/route_rules.gd")
const SIZE := Vector2(18, 26)
var sentry := false
var player: FeelPlayer
var timer := Rules.ACQUIRE_TICKS
var aiming := false

func _ready() -> void:
	max_hp = 6 if sentry else 4
	body_size = SIZE
	contact_size = Vector2(15, 17)
	if sentry:
		patrol_distance = 0
		move_speed = 0
	super()
	_contact_area.position.y = 3
	_contact_area.collision_mask = 0
	_contact_area.monitorable = true
	_contact_area.set_meta("contact", 2)

func can_touch() -> bool:
	return not dead

func _physics_process(delta: float) -> void:
	if not dead and absf(player.position.x - position.x) > 185:
		timer = Rules.ACQUIRE_TICKS
		aiming = false
		return
	super(delta)
	if dead or not sentry:
		return
	var dx := player.position.x - position.x
	direction = -1 if dx < 0 else 1
	var camera := get_viewport().get_camera_2d()
	var protected_spawn := absf(player.position.x - player.spawn_point.x) <= 14
	if protected_spawn or player.death_ticks or absf(dx) > 125 or absf(player.position.y - position.y) > 23 or not Rules.clear_sight(self, player, camera):
		timer = Rules.ACQUIRE_TICKS
	else:
		timer -= 1
		if timer <= 0:
			timer = 105
			var bolt := ScrapProjectile.new()
			bolt.position = position + Vector2(10 * direction, -4)
			bolt.velocity = Vector2(95 * direction, 0)
			bolt.projectile_gravity = 0
			bolt.life_ticks = 84
			get_parent().add_child(bolt)
			bolt.collision_mask = 1
	aiming = timer <= Rules.WARNING_TICKS

func _draw() -> void:
	if dead:
		super()
		return
	draw_set_transform(Vector2(0,3), 0, Vector2(direction, 1))
	var ink := Color("130f28")
	var hi := Color("fff8dd") if flash_ticks > 0 else Color("ffca58" if sentry else "6be6d6")
	var lo := Color("b34939" if sentry else "296b8b")
	var step := 1 if velocity.x and Engine.get_physics_frames() % 12 < 6 else 0
	for x in [-8, 2]:
		var foot: int = x + (step if x < 0 else -step)
		draw_rect(Rect2(foot, 4, 7, 6), ink)
		draw_rect(Rect2(foot + 1, 6, 5, 2), lo)
		draw_rect(Rect2(foot + 2, 5, 3, 1), hi)
	draw_rect(Rect2(-7,-16,14,8), ink)
	draw_rect(Rect2(-6,-15,12,5), lo)
	draw_rect(Rect2(-4,-14,8,2), hi)
	draw_rect(Rect2(-10,-6,20,12), ink)
	draw_rect(Rect2(-7,-10,14,17), ink)
	draw_rect(Rect2(-6,-9,12,4), lo)
	draw_rect(Rect2(-5,-9,9,2), hi)
	draw_rect(Rect2(-9,-6,18,3), hi)
	draw_rect(Rect2(-8,-3,4,7), lo)
	draw_rect(Rect2(-3,2,10,3), lo)
	draw_rect(Rect2(-2,2,8,1), hi)
	draw_rect(Rect2(1,-2,6,3), Color("ff4a32" if aiming else "fff2ca"))
	if sentry:
		draw_rect(Rect2(7,-6,6,6), ink)
		draw_rect(Rect2(8,-5,4,3), Color("889abb"))
		if aiming:
			draw_rect(Rect2(12,-6,3,5), Color("ff7354"))
			draw_rect(Rect2(1,-25,2,6), Color("fff377"))
			draw_rect(Rect2(1,-18,2,2), Color("fff377"))
	draw_set_transform(Vector2.ZERO)
