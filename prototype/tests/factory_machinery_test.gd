extends SceneTree

const Factory := preload("res://scripts/runtime/factory_map.gd")
const Belt := preload("res://scripts/runtime/factory_belt.gd")
const SAMPLES := {0:0, 5:3, 15:9, 30:18, 60:36}
const VIEW := Rect2(0, 0, 240, 160)
var checks := 0
var failures := 0
var trace := 0
var stage: Node

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, details: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Factory belt " + details)

func _matches(px: int, tick: int, speed: float) -> bool:
	return absf(px - tick * speed / 60.0) <= 0.501

func _all_segments() -> void:
	var east := 0
	var west := 0
	for zone in Factory.ZONES.size():
		stage._enter(zone)
		var belts: Array = stage.map.belts
		_check(belts.size() == (5 if zone in [7,8,9] else 0), "Z%d count" % (zone+1))
		for belt: Belt in belts:
			var r := belt.rect
			var label := "Z%02d %s" % [zone+1, r]
			var speed := belt.body.constant_linear_velocity.x
			var direction := 1 if stage.map.grid[Vector2i(r.position/16)] == Factory.EAST else -1
			if direction == 1: east += 1
			else: west += 1
			_check(speed == direction * 36, label + " physical speed")
			_check(belt.body.position == r.get_center() and belt.body.get_child(0).shape.size == r.size, label + " bounds")
			_check(belt.body.get_child(0).one_way_collision, label + " solid from below")
			_check(stage.belt_ticks == 0 and belt.travel == 0, label + " initial phase")
			var before := 0
			for tick in 81:
				var dirty := belt.advance(tick, r)
				_check(_matches(belt.travel, tick, speed), "%s F%d drift" % [label,tick])
				if tick != 0: _check(dirty == (belt.travel != before), label + " redundant or missed redraw")
				if tick in SAMPLES:
					_check(belt.travel == SAMPLES[tick] * direction, "%s F%d sample" % [label,tick])
				trace = (trace * 31 + posmod(belt.travel, 48) + int(r.size.x)) % 1000000007
				before = belt.travel
			_check(belt.travel == direction * 48, label + " cycle")
			_check(belt.advance(81, Rect2()) and not belt.on_screen, label + " cull")
			_check(not belt.advance(98, Rect2()), label + " hidden redraw")
			_check(belt.advance(100, r) and belt.travel == direction * 60, label + " camera re-entry")
	_check(east == 9 and west == 6, "direction census")
	_check(not _matches(20,60,36) and not _matches(-36,60,36), "expected rejection of old or reversed travel")
	print("BELT zones=15 east=%d west=%d" % [east,west])

func _ride(zone: int, point: Vector2, speed: int) -> void:
	stage._enter(zone)
	var player: FeelPlayer = stage.player
	player.position = point
	for i in 5: await physics_frame
	var found: Belt
	for b in stage.map.belts:
		if b.rect.has_point(point + Vector2(0, 15)): found = b
	_check(found != null, "missing ride at %s" % point)
	if not found: return
	var start := player.position.x
	var origin := found.travel
	var clock: int = stage.belt_ticks
	paused = true
	for i in 5: await physics_frame
	_check(stage.belt_ticks == clock and found.travel == origin and player.position.x == start, "pause drift")
	paused = false
	for t in range(1,61):
		await physics_frame
		var dx := player.position.x - start
		_check(player.is_on_floor() and found.on_screen, "Z%d lost the floor F%d" % [zone+1,t])
		_check(absf(dx - (found.travel - origin)) <= 1.0, "Z%d foot slip F%d" % [zone+1,t])
	_check(absf(player.position.x - start - speed) < 0.1, "ride distance")
	print("BELT ride Z%d player=%.2f surface=%d" % [zone+1, player.position.x - start, found.travel - origin])
	var old_body := found.body
	stage._retry()
	for i in 6:
		await physics_frame
		if not is_instance_valid(old_body): break
	_check(not is_instance_valid(old_body) and stage.belt_ticks < 3, "retry retained old floor or clock")
	for b in stage.map.belts:
		_check(_matches(b.travel, stage.belt_ticks, b.body.constant_linear_velocity.x), "retry phase")

# The optional graphical run exercises the actual draw commands. A striped
# diagnostic atlas gives each source column a unique value without using art.
func _pixels(pair: Array[Belt]) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(112,32)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := Node2D.new()
	viewport.add_child(canvas)
	var image := Image.create(112,32,false,Image.FORMAT_RGBA8)
	for x in 112:
		image.fill_rect(Rect2i(x,0,1,32),Color8(x*2,0,0))
	var atlas := ImageTexture.create_from_image(image)
	canvas.draw.connect(func():
		for b in pair: b.draw(canvas, atlas))
	for step in 48:
		for b in pair: b.advance(roundi(step * 60.0 / 36.0), VIEW)
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		var result := viewport.get_texture().get_image()
		# Treads are inset 2 px, wheel housings extend 1 px farther.
		var bounds := result.get_used_rect()
		_check(bounds == Rect2i(9,8,94,14), "paint bounds %s step %d" % [bounds,step])
		for b in pair:
			var x := int(b.rect.position.x)
			var shift := step if x == 8 else -step
			for u in range(2,46):
				var expected := x + 16 + posmod(u - shift,16)
				_check(result.get_pixel(x+u,10).r8 == expected*2, "panel seam x=%d step=%d" % [x+u,step])
			# The leading pixel of the bright chevron follows the surface.
			var direction := 1 if x == 8 else -1
			var tip := 8 + posmod(shift + direction - 8,24)
			_check(result.get_pixel(x+tip,14).to_rgba32() == Belt.LIGHT.to_rgba32(), "chevron phase %d" % step)
			var rim: Vector2 = Belt.RIM[posmod(shift,12)]
			for cx in [x+4,x+43]:
				var marker := result.get_pixel(cx+int(rim.x),18+int(rim.y))
				_check(marker.to_rgba32() == Belt.LIGHT.to_rgba32(), "wheel x=%d step=%d" % [cx,step])
			for edge in [x,x+47]:
				for y in range(8,24):
					_check(result.get_pixel(edge,y).a == 0.0, "edge bleed x=%d" % edge)
	viewport.free()
	print("BELT pixels=48 phases both directions")

func _adjacent() -> void:
	var lab := Node2D.new()
	var pair: Array[Belt] = []
	for i in 2:
		var r := Rect2(8+i*48,8,48,16)
		var body := Factory.solid(lab,r,true)
		body.constant_linear_velocity.x = 36 if i == 0 else -36
		pair.append(Belt.new(r,body))
	for t in 81:
		for b in pair: b.advance(t,VIEW)
		_check(pair[0].travel == -pair[1].travel, "adjacent direction F%d" % t)
	_check(Belt.RIM[1].x > Belt.RIM[0].x and Belt.RIM[-1].x < Belt.RIM[0].x, "wheel direction")
	if DisplayServer.get_name() != "headless": await _pixels(pair)
	lab.free()

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_machinery_test.json"
	if not Factory.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await physics_frame
	stage = current_scene
	_all_segments()
	await _ride(7, Vector2(112,241), -36)
	await _ride(8, Vector2(210,113), 36)
	# Let the audio mixer release the last zone stream during pixel sampling.
	stage.music.stop()
	stage.music.stream = null
	await _adjacent()
	print("BELT RESULT checks=%d failures=%d trace=%d" % [checks,failures,trace])
	quit(1 if failures else 0)
