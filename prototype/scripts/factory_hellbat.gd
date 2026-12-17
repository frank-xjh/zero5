extends CharacterBody2D

const Frames := preload("res://scripts/runtime/hellbat_frames.gd")
const MAX_HP := 36
var art := Frames.new()
var player: FeelPlayer
var hp := MAX_HP
var tick := 0
var flash := 0
var start_x := 216.0
var facing := -1
var track := 4
var frame := 0

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.ENEMY
	collision_layer = 8
	collision_mask = 0
	add_to_group("damageable")
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30,56)
	var body := CollisionShape2D.new()
	body.shape = shape
	body.position.y = -30
	add_child(body)
	var touch := Area2D.new()
	touch.collision_layer = 16
	touch.collision_mask = 0
	touch.set_meta("contact",3)
	touch.add_child(body.duplicate())
	add_child(touch)

func can_touch() -> bool:
	return hp > 0 and tick > 30

func take_damage(amount: int, _source: Vector2, _kind: String) -> void:
	if flash or not hp: return
	hp = maxi(0,hp-amount)
	flash = 8
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if not hp: return
	flash = maxi(0,flash-1)
	tick += 1
	track = 4
	frame = tick % 50
	if tick < 66:
		position.y = 141 - 26*sin(tick*PI/66)
	elif tick < 144:
		track = 8
		frame = tick-66
		if tick == 94 or (tick == 124 and hp <= MAX_HP/2):
			_volley()
	elif tick < 180:
		track = 9
		frame = tick-144
	elif tick < 216:
		track = 19
		frame = tick-180
		position.x = lerpf(start_x,272-start_x,frame/35.0)
	elif tick == 216:
		start_x = position.x
		facing *= -1
	elif tick >= 276:
		tick = 0
	queue_redraw()

func _volley() -> void:
	var origin := position+Vector2(facing*18,-38)
	var aim := origin.direction_to(player.position)
	for angle in [-0.34,0.0,0.34]:
		var shot := ScrapProjectile.new()
		shot.position = origin
		shot.velocity = aim.rotated(angle)*104
		shot.projectile_gravity = 0
		get_parent().add_child(shot)
		shot.collision_mask = 1

func _draw() -> void:
	if hp == 0: return
	draw_set_transform(Vector2.ZERO,0,Vector2(-facing,1))
	if track == 9:
		for i in 14:
			draw_rect(Rect2(-12*i,-16,6,2),Color("ffaf48"))
	draw_texture(art.pose(track,frame),-Vector2(Frames.PIVOT),Color(2,2,2) if flash > 3 else Color.WHITE)
