extends SceneTree

# Geometry checks complement real input replays. All coordinates are logical pixels.
const Rules := preload("res://scripts/runtime/route_rules.gd")
const WIDTH := Rules.WIDTH
const HEIGHT := Rules.HEIGHT
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	root.get_node("SessionService").save_path = "user://layout_test.json"
	_check(root.get_visible_rect().size == Vector2(WIDTH, HEIGHT), "logical viewport changed")
	for name in ["foundry", "skyway"]:
		change_scene_to_file("res://scenes/%s.tscn" % name)
		for i in 4: await physics_frame
		var stage := current_scene
		var p: FeelPlayer = stage.player
		var decks: Array = stage.art.floors if name == "foundry" else stage.DECKS
		var foot: float = p._body_shape.size.y / 2
		var half: float = FeelBusterShot.PROFILES[FeelBusterShot.ChargeLevel.NORMAL].collision.y / 2
		var guards: Array = stage.guards
		_check(guards.size() == (stage.GUARDS.size() if name == "foundry" else stage.POSTS.size()), "missing guard")
		for g: PatrolEnemy in guards:
			var floor_y := roundf(g.position.y + g.body_size.y / 2)
			var span := _span(g)
			var supported := false
			for deck: Rect2 in decks:
				if deck.position.y == floor_y and span.x >= deck.position.x and span.y <= deck.end.x:
					supported = true
					_check(span.x - deck.position.x >= Rules.LANDING, "unsafe landing x=%s" % g.position.x)
			_check(supported, "unsupported patrol x=%s" % g.position.x)
			for kind in ["idle", "run"]:
				var height := foot - p.buster_muzzle_local_position(kind).y
				var overlap := minf(height+half,g.body_size.y) - maxf(height-half,0)
				_check(overlap >= Rules.MIN_OVERLAP, "%s shot misses x=%s" % [kind,g.position.x])
			_check(g.process_physics_priority < p.process_physics_priority, "actor phase order")
		# Every moving camera interval, including windows straddling room seams.
		for x in range(0,stage.camera.limit_right-WIDTH+1):
			var count := 0
			var ranged := 0
			for g: PatrolEnemy in guards:
				var span := _span(g)
				if span.x < x+WIDTH and span.y > x:
					count += 1
					if g.sentry: ranged += 1
			if count > Rules.MAX_VISIBLE or ranged > Rules.MAX_SENTRIES:
				_check(false, "%s crowded at camera left %s" % [name,x])
				break
		if name == "skyway":
			await _sentry_check(stage)
			for i in range(1,decks.size()):
				var a: Rect2 = decks[i-1]
				var b: Rect2 = decks[i]
				var view := Rect2(a.end.x - 14 + 24 - WIDTH/2,0,WIDTH,HEIGHT)
				var issue := Rules.jump_error(a,b,view)
				_check(issue.is_empty(), "jump %s: %s" % [i,issue])
				_check(Rules.jump_error(a,b,Rect2(view.position-Vector2(120,0),view.size)) == "blind landing", "reject hidden deck")
	print("LAYOUT: ",failures," failures")
	quit(1 if failures else 0)

func _span(g: PatrolEnemy) -> Vector2:
	var radius := g.patrol_distance + g.body_size.x / 2
	return Vector2(g.patrol_origin_x - radius,g.patrol_origin_x + radius)

func _sentry_check(stage: Node) -> void:
	var sentry: PatrolEnemy = stage.guards[1]
	var player: FeelPlayer = stage.player
	player.position = Vector2(300,109)
	var cover := StaticBody2D.new()
	var box := CollisionShape2D.new()
	box.shape = RectangleShape2D.new()
	box.shape.size = Vector2(8,60)
	cover.position = Vector2(350,94)
	cover.add_child(box)
	stage.add_child(cover)
	for i in Rules.ACQUIRE_TICKS+3: await physics_frame
	_check(sentry.timer == Rules.ACQUIRE_TICKS and get_nodes_in_group("scrap_projectile").is_empty(),"sentry charged through cover")
	cover.queue_free()
	var warnings := 0
	for i in Rules.ACQUIRE_TICKS+6:
		await physics_frame
		if sentry.aiming: warnings += 1
		if not get_nodes_in_group("scrap_projectile").is_empty(): break
	_check(warnings == Rules.WARNING_TICKS and not get_nodes_in_group("scrap_projectile").is_empty(),"telegraph before firing")
