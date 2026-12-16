extends SceneTree

const BOSS := preload("res://scripts/scrap_behemoth.gd")
const PROJECTILE := preload("res://scripts/scrap_projectile.gd")

var failures := 0


class TestPlayer:
	extends CharacterBody2D

	var damage_taken := 0
	var last_damage_kind := "-"


	func _ready() -> void:
		collision_layer = 2
		collision_mask = 1 | 16
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14, 28)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		add_child(collision)
		add_to_group("player")


	func take_damage(amount: int, _source_position: Vector2, kind: String = "contact") -> void:
		damage_taken += amount
		last_damage_kind = kind


class TestWorld:
	extends StaticBody2D


	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(24, 24)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		add_child(collision)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_damage_armor_and_contact()
	await _test_projectile_contract()
	await _test_state_cycle_and_volley()
	await _test_defeat()

	if failures == 0:
		print("SCRAP_BEHEMOTH_TEST: PASS")
		quit(0)
	else:
		push_error("SCRAP_BEHEMOTH_TEST: %d failure(s)" % failures)
		quit(1)


func _test_damage_armor_and_contact() -> void:
	var boss := _make_stationary_boss(Vector2(100, 100))
	boss.polarity_cooldown_ticks = 2
	var health_events: Array[int] = []
	var armor_events: Array[int] = []
	boss.health_changed.connect(func(current: int, _maximum: int) -> void: health_events.append(current))
	boss.armor_changed.connect(func(current: int, _maximum: int) -> void: armor_events.append(current))
	root.add_child(boss)
	await process_frame

	_check(boss.collision_layer == 8 and boss.collision_mask == 1, "boss body is Damageable 8 and masks World 1")
	_check(boss._contact_area.collision_layer == 16 and boss._contact_area.collision_mask == 2, "boss contact is Hazard 16 and masks Player 2")
	_check(boss.hp == ScrapBehemoth.MAX_HP and boss.armor_plates == 4, "boss starts with one full 32-HP RMZ gauge stock and four armor plates")
	boss.take_damage(2, Vector2.ZERO, "saber-1")
	boss.take_damage(1, Vector2.ZERO, "buster")
	boss.take_damage(9, Vector2.ZERO, "hazard")
	_check(boss.hp == ScrapBehemoth.MAX_HP - 3 and boss.last_hit == "buster", "Saber and Buster damage apply while non-weapon damage is rejected")
	_check(health_events == [ScrapBehemoth.MAX_HP - 2, ScrapBehemoth.MAX_HP - 3], "health_changed reports each accepted weapon hit")

	_check(boss.apply_polarity(1), "positive polarity removes one armor plate")
	_check(not boss.apply_polarity(-1), "polarity cooldown rejects an immediate second removal")
	await _wait_physics(3)
	_check(boss.apply_polarity(-1), "negative polarity removes one plate after cooldown")
	await _wait_physics(3)
	_check(boss.apply_polarity(1), "positive polarity can be reused after cooldown")
	await _wait_physics(3)
	_check(boss.apply_polarity(-1), "the fourth valid polarity removes the last plate")
	_check(boss.armor_plates == 0 and armor_events == [3, 2, 1, 0], "each accepted polarity removes exactly one of four plates")

	var player := TestPlayer.new()
	player.position = boss.position
	root.add_child(player)
	await _wait_physics(3)
	_check(player.damage_taken == boss.contact_damage and player.last_damage_kind == "boss_contact", "independent contact area damages Player layer bodies")

	player.queue_free()
	boss.queue_free()
	await process_frame


func _test_projectile_contract() -> void:
	var player := TestPlayer.new()
	player.position = Vector2(240, 100)
	root.add_child(player)
	var projectile := PROJECTILE.new() as ScrapProjectile
	projectile.position = player.position + Vector2(64, 0)
	projectile.velocity = Vector2.ZERO
	projectile.projectile_gravity = 0.0
	root.add_child(projectile)
	await process_frame
	var expected_damage: int = projectile.damage
	var projectile_reference: WeakRef = weakref(projectile)
	_check(projectile.collision_layer == 16 and projectile.collision_mask == (1 | 2), "debris is Hazard 16 and detects World and Player")
	projectile.global_position = player.global_position
	await _wait_physics(3)
	_check(player.damage_taken == expected_damage and player.last_damage_kind == "scrap_debris", "debris damages Player through the common damage contract")
	_check(projectile_reference.get_ref() == null, "debris disappears after hitting Player")

	var wall := TestWorld.new()
	wall.position = Vector2(320, 100)
	root.add_child(wall)
	var wall_projectile := PROJECTILE.new() as ScrapProjectile
	wall_projectile.position = wall.position + Vector2(-40, 0)
	wall_projectile.velocity = Vector2(240, 0)
	wall_projectile.projectile_gravity = 0.0
	var wall_projectile_reference: WeakRef = weakref(wall_projectile)
	root.add_child(wall_projectile)
	await _wait_physics(15)
	_check(wall_projectile_reference.get_ref() == null, "debris disappears after hitting World")

	player.queue_free()
	wall.queue_free()
	await process_frame


func _test_state_cycle_and_volley() -> void:
	var target := TestPlayer.new()
	target.position = Vector2(500, 100)
	root.add_child(target)
	var boss := _make_stationary_boss(Vector2(400, 100))
	boss.stalk_duration_ticks = 2
	boss.windup_duration_ticks = 2
	boss.charge_duration_ticks = 2
	boss.recover_duration_ticks = 2
	boss.volley_shot_count = 2
	boss.volley_shot_interval_ticks = 1
	boss.volley_end_lag_ticks = 1
	boss.projectile_speed = 0.0
	boss.projectile_gravity = 0.0
	boss.set_player_target(target)
	var states: Array[String] = []
	boss.state_changed.connect(func(state_name: String) -> void: states.append(state_name))
	root.add_child(boss)
	await process_frame

	_check(boss.get_state_name() == "stalk", "state machine starts in stalk")
	var reached_windup := await _await_state(boss, "windup")
	_check(reached_windup, "stalk telegraphs through windup")
	var reached_charge := await _await_state(boss, "charge")
	_check(reached_charge, "windup transitions to charge")
	var reached_recover := await _await_state(boss, "recover")
	_check(reached_recover, "charge has a bounded recovery transition")
	var reached_volley := await _await_state(boss, "debris_volley")
	_check(reached_volley, "recovery transitions to debris volley")
	var reached_stalk := await _await_state(boss, "stalk")
	_check(reached_stalk, "debris volley returns to stalk")
	_check(get_nodes_in_group("scrap_projectile").size() == 2, "debris volley emits the configured shot count")
	_check(states.has("windup") and states.has("charge") and states.has("recover") and states.has("debris_volley"), "all five combat states are observable")

	for projectile in get_nodes_in_group("scrap_projectile"):
		projectile.queue_free()
	target.queue_free()
	boss.queue_free()
	await process_frame


func _test_defeat() -> void:
	var boss := _make_stationary_boss(Vector2(600, 100))
	boss.defeat_duration_ticks = 30
	var defeat_events: Array[int] = []
	boss.defeated.connect(func(_defeated_boss: ScrapBehemoth) -> void: defeat_events.append(1))
	root.add_child(boss)
	await process_frame
	boss.take_damage(ScrapBehemoth.MAX_HP, Vector2.ZERO, "buster_charged")
	await process_frame
	_check(boss.hp == 0 and boss.dead, "maximum weapon damage defeats the boss")
	_check(defeat_events.size() == 1, "defeated emits exactly once")
	_check(boss._body_collision.disabled and boss._contact_collision.disabled and not boss._contact_area.monitoring, "defeat disables body and contact collision")
	boss.take_damage(1, Vector2.ZERO, "buster")
	_check(defeat_events.size() == 1, "a defeated boss ignores further damage")
	boss.queue_free()
	await process_frame


func _make_stationary_boss(at: Vector2) -> ScrapBehemoth:
	var boss := BOSS.new() as ScrapBehemoth
	boss.position = at
	boss.gravity = 0.0
	boss.stalk_speed = 0.0
	boss.charge_speed = 0.0
	boss.stalk_duration_ticks = 600
	boss.arena_bounds = Vector2(-1000, 1000)
	return boss


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _await_state(boss: ScrapBehemoth, expected: String, timeout_ticks := 30) -> bool:
	for _tick in timeout_ticks:
		if boss.get_state_name() == expected:
			return true
		await physics_frame
	return boss.get_state_name() == expected


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
