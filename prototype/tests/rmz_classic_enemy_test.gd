extends SceneTree

const ENEMY := preload("res://scripts/rmz_classic_enemy.gd")
const LIBRARY := preload("res://scripts/rmz_classic_enemy_library.gd")

var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := LIBRARY.catalog()
	_check(int(catalog.get("actor_count", 0)) == 3, "three classic enemy families are catalogued")
	_check(int(catalog.get("resource_count", 0)) == 39, "all classic enemy submotions are reusable Resources")
	var loaded := 0
	for actor_variant: Variant in catalog.get("actors", []):
		if not actor_variant is Dictionary:
			continue
		var actor_id := StringName(actor_variant.get("actor_id", ""))
		for submotion_variant: Variant in actor_variant.get("submotions", []):
			var motion := LIBRARY.load_motion(actor_id, int(submotion_variant.get("submotion", -1)))
			if motion != null and motion.validate():
				loaded += 1
	_check(loaded == 39, "every classic enemy motion loads and validates")

	var mettaur := ENEMY.new() as RmzClassicEnemy
	mettaur.kind = RmzClassicEnemy.Kind.METTAUR
	root.add_child(mettaur)
	await process_frame
	var hidden_hp := mettaur.hp
	mettaur.take_damage(2, Vector2.ZERO, "buster")
	_check(mettaur.hp == hidden_hp, "Mettaur helmet blocks damage while hidden")
	mettaur._set_state(&"exposed", 30, 4)
	mettaur.take_damage(2, Vector2.ZERO, "buster")
	_check(mettaur.hp == hidden_hp - 2, "Mettaur takes damage while exposed")

	var hunter := ENEMY.new() as RmzClassicEnemy
	hunter.kind = RmzClassicEnemy.Kind.PANTHEON_HUNTER
	root.add_child(hunter)
	await process_frame
	_check(hunter.current_submotion == 9 and hunter._motion.loop_start_tick == 0, "Pantheon Hunter uses the original walk loop")

	var batring := ENEMY.new() as RmzClassicEnemy
	batring.kind = RmzClassicEnemy.Kind.BATRING
	root.add_child(batring)
	await process_frame
	_check(batring.state == &"sleep" and batring.current_submotion == 1, "Batring starts folded and dormant")

	mettaur.queue_free()
	hunter.queue_free()
	batring.queue_free()
	await process_frame
	if failures.is_empty():
		print("RMZ CLASSIC ENEMY TEST PASS: 3 enemies, 39 motions")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
