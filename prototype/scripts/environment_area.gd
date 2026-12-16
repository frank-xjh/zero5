class_name EnvironmentArea
extends Area2D

enum Kind { WATER, DAMAGE, SPIKES, VOID }
@export var kind := Kind.WATER
@export var area_size := Vector2(80, 50)
@export var damage := 3

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.CONTACT
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 0
	collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = area_size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_entered)
	body_exited.connect(_exited)

func _entered(body: Node2D) -> void:
	if body is FeelPlayer and kind == Kind.WATER and not body.water_sources.has(self):
		body.water_sources.append(self)

func _exited(body: Node2D) -> void:
	if body is FeelPlayer:
		body.water_sources.erase(self)

func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if not body is FeelPlayer:
			continue
		# Polling also restores water membership after a respawn inside the area.
		if kind == Kind.WATER:
			_entered(body)
		elif kind == Kind.VOID:
			body.kill()
		elif kind == Kind.SPIKES:
			body.take_damage(FeelTuning.MAX_HP, global_position, "spikes")
		else:
			body.take_damage(damage, global_position, "hazard")

func _draw() -> void:
	var rect := Rect2(-area_size * 0.5, area_size)
	if kind == Kind.WATER:
		draw_rect(rect, Color(0.15, 0.55, 0.77, 0.38))
		draw_line(rect.position, rect.position + Vector2(area_size.x, 0), Color("90e5ef"), 2)
	elif kind == Kind.SPIKES:
		for x in range(0, int(area_size.x), 8):
			var origin := rect.position + Vector2(x, 0)
			draw_colored_polygon(PackedVector2Array([origin + Vector2(0, area_size.y), origin + Vector2(4, 0), origin + Vector2(8, area_size.y)]), Color("e6a28f"))
	elif kind == Kind.DAMAGE:
		draw_rect(rect, Color(0.9, 0.28, 0.22, 0.6))
