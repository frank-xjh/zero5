extends SceneTree

# QA03: every Repair Factory zone must rebuild to the same state after repeated
# deaths, manual retries (R), hazard deaths and retries next to the exit. The
# test drives the real stage (repair_lab.tscn) and player; it never calls the
# stage's private retry path itself, only kill(), the reset_lab action or a
# hazard, then compares a snapshot taken a fixed number of ticks after the
# rebuild with one taken the same number of ticks after a clean entry.
const Factory := preload("res://scripts/runtime/factory_map.gd")
const Passage := preload("res://scripts/runtime/factory_passage.gd")
const SETTLE := 6
const DEATHS := 3
const MANUAL := 3
const SAVE := "user://repair_retry_test.json"
const SAVE_BYTES := "{\"version\":1,\"scene\":\"res://scenes/foundry.tscn\",\"marker\":\"qa03\"}"

var checks := 0
var failures := 0
var warnings := 0
var retries_done := 0
var digest := 0
var stage: Node

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("REPAIR RETRY " + label)

func _run() -> void:
	var session := root.get_node("SessionService")
	session.save_path = SAVE
	_write(SAVE, SAVE_BYTES)
	var mission := _read("user://checkpoint.json")
	var session_before := [session.tank_energy, session.crystals, JSON.stringify(session.checkpoint_data)]
	if not Factory.available():
		push_error("Restore the project snapshot before running repair_retry_test")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	for i in 4: await physics_frame
	stage = current_scene
	await _counter_examples()
	for zone in Factory.ZONES.size():
		await _zone(zone)
	# Saves: the factory never writes the mission checkpoint or the session file.
	_check(_read(SAVE) == SAVE_BYTES, "session save file changed")
	_check(_read("user://checkpoint.json") == mission, "mission checkpoint changed")
	var session_after := [session.tank_energy, session.crystals, JSON.stringify(session.checkpoint_data)]
	_check(session_after == session_before, "session inventory or checkpoint changed %s -> %s" % [session_before, session_after])
	print("REPAIR RETRY zones=%d retries=%d checks=%d warnings=%d failures=%d digest=%d" % [
		Factory.ZONES.size(), retries_done, checks, warnings, failures, digest])
	quit(1 if failures else 0)

# --- one zone -----------------------------------------------------------------

func _zone(zone: int) -> void:
	var label := "Z%02d %s" % [zone + 1, Factory.ZONES[zone][0]]
	var base := await _fresh(zone)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var cases := []
	for i in DEATHS: cases.append("death")
	for i in MANUAL: cases.append("manual")
	if not stage.map.hazards.is_empty(): cases.append("hazard")
	var goal: Vector2 = Factory.ZONES[zone][3]
	var has_exit := zone != 11 and zone != 14
	if has_exit:
		cases.append("exit_manual")
		cases.append("exit_death")
	var order: Array[String] = []
	var disturbed := 0
	for kind in cases:
		var before: int = stage.retries
		var old_world: Node = stage.world
		disturbed = maxi(disturbed, await _disturb(zone, kind.begins_with("exit"), goal))
		var trigger := await _trigger(kind, goal)
		_check(trigger, "%s %s trigger never reached the player" % [label, kind])
		# Door input can rebuild the world during the reset key frame itself.
		var rebuilt := not is_instance_valid(old_world) or await _await_rebuild(old_world, 180)
		_check(rebuilt, "%s %s did not rebuild the zone" % [label, kind])
		if not rebuilt: return
		_check(not is_instance_valid(old_world), "%s %s left the old zone alive" % [label, kind])
		_check(stage.retries == before + 1, "%s %s counted %d retries" % [label, kind, stage.retries - before])
		retries_done += 1
		order.append(kind)
		for i in SETTLE: await physics_frame
		var diff := _diff(base, _snapshot())
		_check(diff.is_empty(), "%s after %s (sequence %s) differs: %s" % [label, kind, " ".join(order), diff])
	print("%s retries=%d sequence=%s disturbed_projectiles=%d" % [label, order.size(), " ".join(order), disturbed])
	# The zone repeated cleanly; a fresh entry must not leave extra nodes behind.
	await _fresh(zone)
	var grown := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes
	var stray := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans
	_check(grown == 0 and stray == 0, "%s leaked %d nodes and %d orphans over %d retries" % [label, grown, stray, order.size()])
	if has_exit:
		await _exit_cases(zone, label, goal)

# Exit still advances, and a retry queued while the exit is pending is reported.
# Where the player stands to use the exit: on the goal, or against a seam door.
func _exit_spot(goal: Vector2) -> Vector2:
	if Passage.is_door(stage.passage.outgoing):
		return Vector2(stage.passage.touch_x(), goal.y - 15)
	return goal - Vector2(0, 15)

func _exit_cases(zone: int, label: String, goal: Vector2) -> void:
	var before: int = stage.retries
	var p: FeelPlayer = stage.player
	p.global_position = _exit_spot(goal)
	if stage._locked():
		# Locked encounter: standing on the exit does nothing until the guard falls.
		for i in 40: await physics_frame
		_check(stage.zone == zone and stage.gate_ticks == 0, "%s locked exit opened early" % label)
		for g in get_nodes_in_group("enemy"): g.force_defeat()
	for i in 60 + stage.passage.open_ticks():
		await physics_frame
		if stage.zone != zone: break
	_check(stage.zone == zone + 1 and stage.retries == before, "%s exit did not advance once (zone %d retries +%d)" % [label, stage.zone, stage.retries - before])
	# Race: the exit fired but its deferred rebuild has not run when R arrives.
	await _fresh(zone)
	for g in get_nodes_in_group("enemy"):
		if stage._locked(): g.force_defeat()
	for i in 20: await physics_frame
	p = stage.player
	p.global_position = _exit_spot(goal)
	var old_world: Node = stage.world
	var pending := false
	var is_door := Passage.is_door(stage.passage.outgoing)
	# A door queues the scroll on its last opening tick; R lands on that tick.
	var threshold: int = stage.passage.open_ticks() - 1 if is_door else 8
	for i in threshold + 32:
		await physics_frame
		if stage.gate_ticks >= threshold and stage.world == old_world:
			pending = true
			break
		if stage.world != old_world: break
	if is_door: _check(pending, "%s missing final opening tick" % label)
	if not pending:
		return
	Input.action_press("reset_lab")
	await physics_frame
	Input.action_release("reset_lab")
	for i in 10: await physics_frame
	var players := get_nodes_in_group("player").size()
	_check(players == 1 and get_nodes_in_group("enemy").size() == stage.PATROLS.get(stage.zone, []).size(), "%s pending exit race left %d players" % [label, players])
	var outcome := "advanced" if stage.zone == zone + 1 else "returned to zone %d" % (stage.zone + 1)
	if is_door:
		_check(stage.zone == zone and stage.retries == before+1 and not stage.player.door_2d and stage.old_world == null,
				"%s retry failed to cancel a queued door change" % label)
	elif stage.zone != zone + 1:
		warnings += 1
		print("WARNING %s exit fired, R pressed before the deferred rebuild: %s, retries +%d" % [label, outcome, stage.retries - before])
	else:
		print("%s pending exit race: %s" % [label, outcome])

# The comparison must notice each kind of leftover it is meant to catch.
func _counter_examples() -> void:
	var base := await _fresh(0)
	var extra := FeelPlayer.new()
	stage.world.add_child(extra)
	_check(not _diff(base, _snapshot()).is_empty(), "counter-example: duplicate player not detected")
	extra.free()
	var shot := ClassicEnemyProjectile.new()
	stage.world.add_child(shot)
	_check(not _diff(base, _snapshot()).is_empty(), "counter-example: stale projectile not detected")
	shot.free()
	var guard: Node = get_nodes_in_group("enemy")[0]
	guard.hp -= 1
	_check(not _diff(base, _snapshot()).is_empty(), "counter-example: damaged guard not detected")
	guard.hp += 1
	stage.player.hp -= 1
	_check(not _diff(base, _snapshot()).is_empty(), "counter-example: player health not detected")
	stage.player.hp += 1
	var nodes := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var orphan := Node.new()
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > nodes, "counter-example: orphan node not counted")
	orphan.free()
	_check(_diff(base, _snapshot()).is_empty(), "counter-example cleanup left a difference")
	print("REPAIR RETRY counter-examples detected: duplicate player, stale projectile, damaged guard, player health, orphan node")

# --- driving the stage --------------------------------------------------------

func _fresh(zone: int) -> Dictionary:
	stage._enter(zone)
	for i in SETTLE: await physics_frame
	return _snapshot()

func _await_rebuild(old_world: Node, limit: int) -> bool:
	for i in limit:
		await physics_frame
		if stage.world != old_world: return true
	return false

# Run, shoot, get hurt, make every guard fire and hurt the boss, so stale
# projectiles, damage and timers exist when the retry happens.
func _disturb(zone: int, at_exit: bool, goal: Vector2) -> int:
	var p: FeelPlayer = stage.player
	var fire := p.action_for_weapon("buster")
	for g in get_nodes_in_group("enemy"):
		g.cooldown_ticks = 0
		g._set_state(&"fire", 32, 0)
	if is_instance_valid(stage.boss):
		stage.boss.take_damage(4, Vector2.ZERO, "buster")
	Input.action_press("move_right")
	var seen := 0
	var ticks := 100 if zone == 14 else 24
	for i in ticks:
		if i % 11 == 0: Input.action_press(fire)
		else: Input.action_release(fire)
		await physics_frame
		seen = maxi(seen, _projectiles())
	Input.action_release("move_right")
	Input.action_release(fire)
	p = stage.player
	if p.death_ticks == 0 and p.hp > 1:
		p.take_damage(1, p.global_position + Vector2(8, 0), "contact")
	if at_exit:
		p.global_position = _exit_spot(goal)
		p.velocity = Vector2.ZERO
		for i in 40:
			await physics_frame
			if stage.gate_ticks >= 4: break
		# The locked room opens as soon as the disturbance shots defeat its guard.
		if stage._locked():
			_check(stage.gate_ticks == 0, "Z%02d locked exit counted %d" % [zone + 1, stage.gate_ticks])
		else:
			_check(stage.gate_ticks >= 4 and stage.gate_ticks < 8, "Z%02d exit gate not counting (%d)" % [zone + 1, stage.gate_ticks])
	return seen

func _trigger(kind: String, goal: Vector2) -> bool:
	var p: FeelPlayer = stage.player
	match kind:
		"death", "exit_death":
			p.kill()
			return p.death_ticks > 0
		"manual", "exit_manual":
			Input.action_press("reset_lab")
			await physics_frame
			Input.action_release("reset_lab")
			return true
		"hazard":
			var rect: Rect2 = stage.map.hazards[0]
			p.global_position = rect.get_center() - Vector2(0, 15)
			p.velocity = Vector2.ZERO
			for i in 4:
				await physics_frame
				if p.death_ticks > 0: return true
			return false
	return false

func _projectiles() -> int:
	var count := 0
	for group in ["enemy_projectile", "scrap_projectile", "player_buster"]:
		count += get_nodes_in_group(group).size()
	return count

# --- snapshots ----------------------------------------------------------------

func _r(v: Variant) -> Variant:
	if v is Vector2: return Vector2(snappedf(v.x, 0.01), snappedf(v.y, 0.01))
	if v is float: return snappedf(v, 0.01)
	return v

func _snapshot() -> Dictionary:
	var s := {}
	var p: FeelPlayer = stage.player
	s.stage = [stage.zone, stage.layer, stage.gate_ticks, stage.clear, _r(stage.camera.position), stage.camera.limit_right, stage.camera.limit_bottom]
	var players := get_nodes_in_group("player")
	s.players = players.size()
	s.player_parent = p.get_parent() == stage.world
	s.player = [_r(p.global_position), _r(p.velocity), p.hp, p.state, p.facing, p.death_ticks, p.hurt_ticks, p.invulnerable_ticks, p.ladder == null, _r(p.fall_limit_y)]
	var enemies := []
	for g in get_nodes_in_group("enemy"):
		enemies.append([_r(g.origin), _r(g.global_position), g.hp, g.state, g.direction, g.cooldown_ticks, _r(g.patrol_distance), g.dead, g.get_parent() == stage.world])
	enemies.sort()
	s.enemies = enemies
	s.boss = [_r(stage.boss.global_position), stage.boss.hp, stage.boss.tick] if stage.zone == 14 and is_instance_valid(stage.boss) else []
	s.projectiles = [get_nodes_in_group("enemy_projectile").size(), get_nodes_in_group("scrap_projectile").size(), get_nodes_in_group("player_buster").size()]
	var kinds := {}
	for child in stage.world.get_children():
		var script: Script = child.get_script()
		var key: String = script.resource_path.get_file() if script else child.get_class()
		kinds[key] = kinds.get(key, 0) + 1
	s.world = kinds
	s.worlds = stage.get_children().filter(func(n): return n is Node2D and n.get_child_count() > 0 and n.get_child(0) is Sprite2D).size()
	s.map = [stage.map.hazards.size(), stage.map.belts.size(), stage.map.size]
	digest = (digest * 31 + hash(str(s))) % 1000000007
	return s

func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out := []
	for key in a:
		if str(a[key]) != str(b.get(key)):
			out.append("%s %s -> %s" % [key, a[key], b.get(key)])
	return out

# --- files --------------------------------------------------------------------

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<missing>"
