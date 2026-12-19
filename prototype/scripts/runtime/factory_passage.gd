extends Node2D

# One record per boundary. Both ends use the same style and destination number.
enum Kind { HALL, SHUTTER, LOCK, DROP, BEND, LADDER, BOSS }
const LINKS := [
	Kind.HALL, Kind.HALL, Kind.HALL, Kind.SHUTTER, Kind.SHUTTER,
	Kind.LOCK, Kind.SHUTTER, Kind.HALL, Kind.DROP, Kind.BEND,
	Kind.HALL, Kind.LADDER, Kind.SHUTTER, Kind.BOSS,
]
const HOLD := 8
const PAN := 16
const Door := preload("res://scripts/runtime/factory_door_frames.gd")
var art: Door
var closing := 0
const DARK := Color("101725")
const DEEP := Color("192338")
const RAIL := Color("38455c")
const STEEL := Color("607089")
const EDGE := Color("9baabe")
const LIGHT := Color("70eed4")
const AMBER := Color("ffc461")
const RED := Color("ff775c")
const DIGITS := [0x7b6f,0x2492,0x73e7,0x73cf,0x5bc9,0x79cf,0x79ef,0x7249,0x7bef,0x7bcf]

var index: int
var spawn: Vector2
var goal: Vector2
var width: int
var incoming := -1
var outgoing := -1
var opening := 0
var locked := false
var arrival := 0
var pan_distance := 0.0
var near_exit := false
# Last drawn frame of each door, keyed by entry. Read by the door layout test.
var drawn := {}
var _barrier: StaticBody2D

func setup(zone: int, data: Array, room_width: int, from_x: float, frames: Door) -> void:
	art = frames
	index = zone
	spawn = data[2]
	goal = data[3]
	width = room_width
	if zone > 0: incoming = LINKS[zone-1]
	if zone < LINKS.size(): outgoing = LINKS[zone]
	locked = outgoing == Kind.LOCK
	if locked:
		# Behind the sensor, outside the guard's patrol and the firing lane.
		_barrier = StaticBody2D.new()
		_barrier.position = goal + Vector2(12,-20)
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		shape.shape.size = Vector2(4,40)
		_barrier.add_child(shape)
		add_child(_barrier)
	if from_x >= 0:
		arrival = PAN
		if is_door(incoming): closing = art.tracks[Door.CLOSE].size()
		if incoming in [Kind.HALL, Kind.SHUTTER, Kind.LOCK, Kind.BOSS]:
			pan_distance = clampf(from_x - spawn.x, 0.0, 192.0)

static func is_door(kind: int) -> bool:
	return kind in [Kind.SHUTTER, Kind.LOCK, Kind.BOSS]

func open_ticks() -> int:
	return art.tracks[Door.OPEN].size()

func advance_opening() -> void:
	opening += 1
	queue_redraw()

func camera_shift() -> float:
	return -roundf(pan_distance * smoothstep(0.0, PAN, arrival))

func update_gate(feet: Vector2, sealed: bool) -> void:
	if arrival > 0:
		arrival -= 1
		queue_redraw()
	elif closing > 0:
		closing -= 1
		queue_redraw()
	if outgoing < 0: return
	if locked != sealed:
		locked = sealed
		if not locked and _barrier:
			_barrier.queue_free()
			_barrier = null
		queue_redraw()
	near_exit = absf(feet.x - goal.x) <= 60 and absf(feet.y - goal.y) <= 52

func reached(player: FeelPlayer) -> bool:
	if outgoing < 0 or locked or player.death_ticks: return false
	var feet := player.position + Vector2(0,15)
	if is_door(outgoing):
		# The 64 px opening also accepts an airborne player. Never detach a ladder.
		return player.ladder == null and player.hurt_ticks == 0 and absf(feet.x-goal.x) < 12 \
				and feet.y >= goal.y-48 and feet.y < goal.y+6
	if outgoing == Kind.LADDER:
		return player.ladder != null and absf(feet.x - goal.x) < 16 and feet.y < 52
	if outgoing == Kind.DROP and player.ladder != null:
		return absf(feet.x - goal.x) < 16 and absf(feet.y - goal.y) < 24
	return player.is_on_floor() and absf(feet.x-goal.x) < 16 and absf(feet.y-goal.y) < 6

func _draw() -> void:
	if incoming >= 0:
		match incoming:
			Kind.DROP: _hatch(Vector2(spawn.x,20), 1, index+1)
			Kind.LADDER: _hatch(spawn, -1, index+1)
			_: _hall(spawn, -1, incoming, index+1, true)
	if outgoing < 0: return
	match outgoing:
		Kind.LADDER: _hatch(Vector2(goal.x,20), -1, index+2)
		Kind.DROP: _hatch(goal, 1, index+2)
		_: _hall(goal, -1 if outgoing == Kind.BEND else 1, outgoing, index+2, false)

func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x,y,w,h), color)

func _sign(x: int, y: int, number: int, color: Color) -> void:
	_box(x-8,y-2,16,9,DARK)
	for digit in [number / 10, number % 10]:
		for i in 15:
			if DIGITS[digit] & (1 << (14-i)):
				_box(x-4+i%3, y+i/3, 1, 1, color)
		x += 5

# Continue the conduit outside the new room while the camera passes the jamb.
# Its rails are anchored to world coordinates, including the last pan frame.
func _approach(left: int, top: int, floor_y: int, color: Color) -> void:
	_box(left, -80, -left, floor_y+240, DARK)
	for x in range(left, 0, 48):
		_box(x+1,top-54,37,50,DEEP)
		_box(x+4,top-42,30,9,RAIL)
		_box(x+6,top-40,26,5,DARK)
		_box(x+6,top-21,25,6,DARK)
		_box(x+9,top-20,19,2,color)
		_box(x+1,floor_y+8,37,46,DEEP)
		for dy in [13,19,25]:
			_box(x+5,floor_y+dy,27,3,RAIL)
	for dy in [-64,-57,-11]:
		_box(left,top+dy,-left,5,RAIL)
		_box(left,top+dy,-left,1,STEEL)
	_box(left,floor_y,-left,7,RAIL)
	_box(left,floor_y+1,-left,1,STEEL)

func _hall(feet: Vector2, side: int, kind: int, number: int, entry: bool) -> void:
	var heavy := is_door(kind)
	var blocked := locked and not entry
	var color := RED if blocked or kind == Kind.BOSS else AMBER if heavy else LIGHT
	var height := 64 if heavy else 38
	var x := int(feet.x)
	var y := int(feet.y)
	var center := x + (side * 16 if entry else 0)
	# The short corridor extends behind the camera while it catches up on entry.
	# Its room-side edge stops at the jamb, as at the exit.
	var left := (-192 if camera_shift() != 0 and entry else 0) if side < 0 else room_edge(center, side)
	var right := room_edge(center, side) if side < 0 else width
	var span := right-left
	var top := y-height
	if left < 0:
		_approach(left, top, y, color)
	_box(left,top,span,height,DEEP)
	_box(left,top,span,6,DARK)
	_box(left,top+9,span,2,RAIL)
	_box(left,y-8,span,8,DARK)
	for i in range(left+3,right-5,16):
		_box(i,top+6,4,height-8,RAIL)
		_box(i+1,top+6,1,height-9,STEEL)
		_box(i,y-6,4,2,color)
	_box(left,y-2,span,2,STEEL)
	_box(left,y-2,span,1,EDGE)
	var post := center - side*13
	_box(post-3,top-2,7,height+2,DARK)
	_box(post-2,top,5,height,STEEL)
	_box(post-1,top+1,3,height-3,RAIL)
	_box(post-1,top+9,2,8,color)
	_box(post-1,y-8,2,4,color)
	if heavy:
		var track := 0
		var tick := 0
		if entry and arrival > 0:
			track = 1
		elif entry and closing > 0:
			track = Door.CLOSE
			tick = art.tracks[Door.CLOSE].size()-closing
		elif not entry and opening > 0:
			track = Door.OPEN
			tick = opening-1
		var pose := art.pose(track,tick)
		# This export stores the left face. Mirror it at the destination.
		draw_set_transform(Vector2(leaf_pivot_x(center, entry),y),0,Vector2(-1 if entry else 1,1))
		# The caps reach 12 px into the ceiling and the floor. Those rows stay
		# behind the header and the floor tiles, so only the opening is drawn.
		var rows := leaf_rows(height)
		draw_texture_rect_region(pose, Rect2(-Door.PIVOT.x, rows.x, Door.SIZE.x, rows.y-rows.x),
				Rect2(0, Door.PIVOT.y+rows.x, Door.SIZE.x, rows.y-rows.x))
		draw_set_transform(Vector2.ZERO)
		drawn[entry] = {"frame": art.tracks[track][clampi(tick,0,art.tracks[track].size()-1)],
				"pivot": Vector2i(leaf_pivot_x(center, entry), y), "mirror": entry, "rows": rows,
				"center": center, "top": top, "floor": y, "post": post, "side": side,
				"room_edge": room_edge(center, side)}
	_box(center-16,top-4,33,9,DARK)
	_box(center-15,top-3,31,2,EDGE)
	_box(center-15,top-1,31,4,RAIL)
	for dx in [-13,9]:
		_box(center+dx,top,5,2,color)
	_sign(center,top-1,number,color)
	if blocked:
		_box(x-4,y-24,9,7,RED)
		draw_rect(Rect2(x-3,y-29,7,7),RED,false,2)
		_box(x,y-22,1,3,DARK)
	elif not heavy and (not entry or arrival):
		var dir := 1 if entry else side
		for i in 2:
			for dy in range(-3,4):
				_box(x + dir*(4+i*6-absi(dy)),y-19+dy,2,1,color)

# Door leaf geometry, shared by the drawing and its test. The pivot sits on the
# floor line, 16 px from the frame center toward the corridor.
static func leaf_pivot_x(center: int, entry: bool) -> int:
	return center - 16 if entry else center + 16

# The corridor box ends on the room side inside the jamb at both ends.
static func room_edge(center: int, side: int) -> int:
	return center - side*15

# Rows of the leaf drawn above the pivot: from the frame top to the floor line.
static func leaf_rows(height: int) -> Vector2i:
	return Vector2i(-height, 0)

func _hatch(at: Vector2, direction: int, number: int) -> void:
	var x := int(at.x)
	var y := int(at.y)
	_box(x-18,y-4,36,4,DARK)
	_box(x-18,y-4,36,1,STEEL)
	var housing := y if y == 20 else y-22
	for dx in [-18,14]:
		_box(x+dx,housing,4,19,RAIL)
		_box(x+dx+1,housing+2,1,15,EDGE)
	for dx in [-18,12]:
		_box(x+dx,y-3,6,2,LIGHT)
	var base := y+8 if y == 20 else y-14
	for i in 2:
		for dx in range(-4,5):
			_box(x+dx,base+direction*(i*5-absi(dx)),1,2,LIGHT)
	_sign(x-25,base-2,number,LIGHT)
