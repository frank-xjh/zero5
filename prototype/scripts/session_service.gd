extends Node

const SAVE_PATH := "user://checkpoint.json"
const SCENES := ["res://scenes/foundry.tscn", "res://scenes/feel_lab.tscn", "res://scenes/ferric_slice.tscn", "res://scenes/interaction_lab.tscn"]
var save_path := SAVE_PATH
var tank_energy := 0
var crystals := 0
var stage: Node
var checkpoint_data: Dictionary = {}
var pending_restore: Dictionary = {}
var last_error := ""

func register_stage(value: Node) -> void:
	if get_tree().current_scene != value:
		return
	stage = value
	if not pending_restore.is_empty():
		checkpoint_data = pending_restore.duplicate(true)
		pending_restore.clear()
		_restore_world(checkpoint_data)
	else:
		tank_energy = 0
		crystals = 0
		capture_checkpoint()
	if stage.get("player") != null:
		stage.player.respawned.connect(_on_respawn)
	for checkpoint: Node in get_tree().get_nodes_in_group("checkpoint"):
		checkpoint.activated.connect(_on_checkpoint)

func _on_checkpoint(_point: Node, _player: Node, _position: Vector2) -> void:
	capture_checkpoint.call_deferred()

func capture_checkpoint() -> void:
	if not is_instance_valid(stage):
		return
	var player: Node2D = stage.player
	checkpoint_data = {"version": 1, "scene": stage.scene_file_path, "spawn": [player.spawn_point.x, player.spawn_point.y], "tank": tank_energy, "crystals": crystals}
	if stage.has_method("capture_progress"):
		checkpoint_data["world"] = stage.capture_progress()
	save_checkpoint()

func save_checkpoint() -> bool:
	last_error = "无法写入存档"
	if checkpoint_data.is_empty():
		return false
	var data := checkpoint_data.duplicate(true)
	data["tank"] = tank_energy
	data["crystals"] = crystals
	if is_instance_valid(stage) and stage.has_method("sync_inventory"):
		stage.sync_inventory(data.world)
	var temporary := save_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = "无法写入存档"
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(save_path)) != OK:
		return false
	last_error = ""
	return true

func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not parsed is Dictionary or parsed.get("version") != 1 or parsed.get("scene") not in SCENES:
		return {}
	var spawn: Variant = parsed.get("spawn")
	if not spawn is Array or spawn.size() != 2:
		return {}
	for coordinate: Variant in spawn:
		if not (coordinate is float or coordinate is int) or not is_finite(float(coordinate)) or absf(float(coordinate)) > 100000:
			return {}
	for key in ["tank", "crystals"]:
		if not (parsed.get(key, 0) is float or parsed.get(key, 0) is int):
			return {}
	if not parsed.get("world", {}) is Dictionary:
		return {}
	var world: Dictionary = parsed.get("world", {})
	if parsed.scene == "res://scenes/foundry.tscn":
		var foundry := preload("res://scripts/foundry_progress.gd")
		if not foundry.valid(world, spawn):
			return {}
	if world.has("alive"):
		if not world.alive is Array or world.alive.size() > 100:
			return {}
		for alive: Variant in world.alive:
			if not alive is bool:
				return {}
	if world.has("polarity"):
		if not (world.polarity is int or world.polarity is float) or float(world.polarity) not in [-1.0, 1.0]:
			return {}
	return parsed

func continue_game() -> bool:
	var data := read_save()
	if data.is_empty():
		return false
	pending_restore = data
	get_tree().paused = false
	return get_tree().change_scene_to_file(data.scene) == OK

func retry() -> void:
	if not is_instance_valid(stage):
		return
	pending_restore = checkpoint_data.duplicate(true)
	pending_restore["tank"] = tank_energy
	pending_restore["crystals"] = crystals
	if stage.has_method("sync_inventory"):
		stage.sync_inventory(pending_restore.world)
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_respawn() -> void:
	# Reloading also resets enemies, projectiles, breakables and room triggers.
	retry.call_deferred()

func _restore_world(data: Dictionary) -> void:
	tank_energy = clampi(int(data.get("tank", 0)), 0, 32)
	crystals = clampi(int(data.get("crystals", 0)), 0, 9999)
	if stage.has_method("restore_progress"):
		stage.restore_progress(data.get("world", {}))
	stage.player.spawn_point = Vector2(float(data.spawn[0]), float(data.spawn[1]))
	stage.player.global_position = stage.player.spawn_point
	stage.player.velocity = Vector2.ZERO

func use_tank(player: Node) -> int:
	if player.death_ticks > 0:
		return 0
	var used := mini(tank_energy, FeelTuning.MAX_HP - int(player.hp))
	if used > 0:
		tank_energy -= used
		player.heal(used)
	return used

func collect_health(player: Node, amount: int) -> void:
	var restored: int = player.heal(amount)
	tank_energy = mini(32, tank_energy + amount - restored)
