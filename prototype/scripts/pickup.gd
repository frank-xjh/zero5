class_name SupplyPickup
extends Area2D

enum Kind { HEALTH, CRYSTAL }
@export var kind := Kind.HEALTH
@export var amount := 4
var collected := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 0
	collision_mask = 2
	var shape := CircleShape2D.new()
	shape.radius = 7
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(collect)

func collect(body: Node2D) -> void:
	if collected or not body is FeelPlayer or body.death_ticks > 0:
		return
	collected = true
	var session := get_node_or_null("/root/SessionService")
	if kind == Kind.HEALTH:
		if session != null:
			session.collect_health(body, amount)
		else:
			body.heal(amount)
	elif session != null:
		session.crystals = mini(9999, session.crystals + amount)
	get_node("/root/SoundService").play("pickup")
	queue_free()

func _draw() -> void:
	var color := Color("79efbf") if kind == Kind.HEALTH else Color("85c9ff")
	draw_rect(Rect2(-5, -5, 10, 10), Color("102a32"))
	draw_rect(Rect2(-5, -5, 10, 10), color, false)
	if kind == Kind.HEALTH:
		draw_rect(Rect2(-3, -1, 6, 2), color)
		draw_rect(Rect2(-1, -3, 2, 6), color)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(0,-4),Vector2(3,0),Vector2(0,4),Vector2(-3,0)]), color)
