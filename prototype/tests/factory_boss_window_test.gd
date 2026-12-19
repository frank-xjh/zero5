extends SceneTree

# Z15 input replay. No forced positions, hit results, invulnerability or AI states.
const Factory := preload("res://scripts/runtime/factory_map.gd")
var stage: Node
var checks := 0
var failures := 0
var trace := 0
var label: String

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Z15 %s F%d player=%s boss=%s %s" % [
		label, stage.boss.tick, stage.player.position, stage.boss.position, detail])

func _trial(health: int, jump: int, variant := "dodge") -> void:
	stage._enter(14)
	var boss = stage.boss
	var player: FeelPlayer = stage.player
	boss.hp = health
	label = "%s hp=%d jump=%d" % [variant, health, jump]
	var saber := player.action_for_weapon("saber")
	var shots: Array[int] = []
	var locked := {}
	var hits: Array[int] = []
	var counters: Array[int] = []
	var low := health <= 18
	stage.world.child_entered_tree.connect(func(node: Node) -> void:
		if node is ScrapProjectile:
			shots.append(boss.tick)
			var aim: Vector2 = locked.get(boss.tick, Vector2.ZERO)
			var angle: float = [-0.34, 0.0, 0.34][(shots.size() - 1) % 3]
			_check(node.velocity.is_equal_approx(aim.rotated(angle) * 104), "shot moved off advertised ray"))
	for f in range(1, 277):
		if f == 4: Input.action_press("move_right")
		if f == 52: Input.action_release("move_right")
		if f == 97 and variant == "late": boss.take_damage(1, player.position, "buster")
		if f == jump and variant != "skip_volley": Input.action_press("jump")
		if f == 103: Input.action_press("move_right")
		if f == 130: Input.action_release("move_right")
		if f == 140: Input.action_release("jump")
		if f == 167 and variant != "skip_dash": Input.action_press("jump")
		if f == 191: Input.action_press("move_left")
		if f == 205: Input.action_release("jump")
		if f == 235: Input.action_press(saber)
		if f == 236: Input.action_release(saber)
		if f == (242 if variant == "linger" else 239): Input.action_release("move_left")
		var old_hp := player.hp
		var old_boss_hp: int = boss.hp
		await physics_frame
		if player.hp < old_hp: hits.append(f)
		if boss.hp < old_boss_hp: counters.append(f)
		if f == 66 or (low and f == 96):
			var muzzle: Vector2 = boss.position + Vector2(boss.facing * 18, -30)
			locked[94 if f == 66 else 114] = muzzle.direction_to(player.position)
		var pending := 94 if f >= 66 and f < 94 else 114 if low and f >= 96 and f < 114 else 0
		_check(boss.shot_tick == pending, "expected warning for F%d" % pending)
		_check((boss.track == 9) == (f >= 144 and f < 180), "wrong dash warning")
		_check((boss.track == 19) == (f >= 180 and f < 216), "wrong dash duration")
		if f >= 180:
			_check(boss.can_touch() == (f < 216 or (f >= 258 and f < 276)), "wrong contact window")
		trace = (trace * 31 + boss.tick + boss.shot_tick + boss.hp + player.hp + shots.size()) % 1000000007
	_check(shots == ([94,94,94,114,114,114] if low else [94,94,94]), "unexpected shots %s" % [shots])
	_check(boss.tick == 0 and boss.facing == 1 and boss.position.x == 56, "cycle did not reset")
	match variant:
		"skip_volley": _check(not hits.is_empty() and hits[0] < 144, "unopposed volley missed")
		"skip_dash": _check(not hits.is_empty() and hits[0] >= 180 and hits[0] < 216, "unopposed dash missed")
		"linger": _check(hits == [258], "contact did not resume at F258")
		_:
			_check(hits.is_empty() and player.hp == FeelTuning.MAX_HP, "unexpected damage %s" % [hits])
			_check(counters == [236] and boss.hp == (18 if variant == "late" else health) - 2, "expected saber hit F236")
	print("BOSS %s shots=%s hits=%s counters=%s" % [label, shots, hits, counters])

func _run() -> void:
	root.get_node("SessionService").save_path = "user://factory_boss_window_test.json"
	if not Factory.available():
		push_error("Restore factory assets before testing")
		quit(1)
		return
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await physics_frame
	stage = current_scene
	for hp in [36,18]:
		for jump in range(101,106):
			await _trial(hp, jump)
	for variant in ["skip_volley", "skip_dash", "linger"]:
		await _trial(18, 103, variant)
	await _trial(19, 103, "late")
	print("BOSS RESULT checks=%d failures=%d trace=%d" % [checks, failures, trace])
	quit(1 if failures else 0)
