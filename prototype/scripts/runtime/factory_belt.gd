extends RefCounted

# A view of one merged one-way floor. It adds no collision or scene nodes.
const TREAD := 16
const MARK_SPACING := 24
const RIM := [
	Vector2(0,-2), Vector2(1,-2), Vector2(2,-1), Vector2(2,0),
	Vector2(2,1), Vector2(1,2), Vector2(0,2), Vector2(-1,2),
	Vector2(-2,1), Vector2(-2,0), Vector2(-2,-1), Vector2(-1,-2),
]
const STEEL := Color("a494b4")
const SHADE := Color("524a6a")
const INK := Color("201839")
const LIGHT := Color("86efd5")

var rect: Rect2
var body: StaticBody2D
var travel := 0
var on_screen := false

func _init(bounds: Rect2, floor_body: StaticBody2D) -> void:
	rect = bounds
	body = floor_body

func advance(tick: int, view: Rect2) -> bool:
	# The floor's signed speed is constant for its lifetime. Round only once,
	# before wrapping, so the fractional distance survives every physics tick.
	var next := roundi(tick * body.constant_linear_velocity.x / Engine.physics_ticks_per_second)
	var shown := view.intersects(rect)
	var changed := shown != on_screen or (shown and travel != next)
	on_screen = shown
	travel = next
	return changed

func draw(canvas: CanvasItem, atlas: Texture2D) -> void:
	if not on_screen: return
	var p := rect.position
	var width := int(rect.size.x)
	var direction := int(signf(body.constant_linear_velocity.x))
	# Slide the original interior panels under the two stationary end caps.
	# Reuse the zone texture and clip the first and last panels at the edges.
	var span := Rect2(2, 0, width - 4, 5)
	var chain := Rect2(8, 5, width - 16, 3)
	var sample := Vector2(16 if width >= 48 else 0, 0)
	for x in range(posmod(travel, TREAD) - TREAD, width, TREAD):
		var tile := Rect2(x, 0, TREAD, 8)
		for band in [span, chain]:
			var part := tile.intersection(band)
			if not part.has_area(): continue
			var src := Rect2(p + sample + part.position - tile.position, part.size)
			var tint := Color.WHITE if band == span else Color("7976a2")
			canvas.draw_texture_rect_region(atlas, Rect2(p + part.position, part.size), src, tint)

	# Inset direction lights stay legible when the player is airborne.
	for x in range(posmod(travel, MARK_SPACING) - MARK_SPACING, width + 5, MARK_SPACING):
		for y in range(-2, 3):
			var column := x + direction * (1 - absi(y))
			_light(canvas, column - 4 * direction, y, Color("54999e"))
			_light(canvas, column, y, LIGHT)

	# Clockwise in screen coordinates moves the top edge to the right.
	var rim: Vector2 = RIM[posmod(travel, RIM.size())]
	for center in [p + Vector2(4, 10), p + Vector2(width - 5, 10)]:
		canvas.draw_rect(Rect2(center - Vector2(3, 1), Vector2(7, 3)), SHADE)
		canvas.draw_rect(Rect2(center - Vector2(1, 3), Vector2(3, 7)), SHADE)
		canvas.draw_rect(Rect2(center - Vector2(2, 2), Vector2(5, 5)), INK)
		canvas.draw_rect(Rect2(center + rim, Vector2.ONE), LIGHT)
		canvas.draw_rect(Rect2(center - rim, Vector2.ONE), STEEL)
		canvas.draw_rect(Rect2(center, Vector2.ONE), Color("e6deee"))

func _light(canvas: CanvasItem, x: int, y: int, color: Color) -> void:
	if x < 8 or x + 2 > rect.size.x - 8: return
	var p := rect.position + Vector2(x, 6 + y)
	canvas.draw_rect(Rect2(p + Vector2.DOWN, Vector2(2, 1)), INK)
	canvas.draw_rect(Rect2(p, Vector2(2, 1)), color)
