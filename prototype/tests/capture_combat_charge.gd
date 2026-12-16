extends SceneTree

const LAB_SCENE := preload("res://scenes/feel_lab.tscn")
const BUSTER_SHOT := preload("res://scripts/buster_shot.gd")


func _init() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var lab := LAB_SCENE.instantiate()
	root.add_child(lab)
	for _frame in 24:
		await process_frame
	await _wait_physics(2)
	var player: FeelPlayer = lab.player
	player.set_physics_process(false)
	player.position = Vector2(180, 82)
	player.invulnerable_ticks = 0

	_prepare_air_hold(player, FeelTuning.SABER_CHARGE_TICKS)
	await _save_view("air_saber_hold_main_charge.png")

	_prepare_buster_player(player, FeelTuning.BUSTER_CHARGE_TICKS)
	var semi := _spawn_shot(lab, player, FeelBusterShot.ChargeLevel.SEMI, 4)
	await _save_view("buster_semi_sub_charge.png")
	semi.queue_free()
	await process_frame

	_prepare_buster_player(player, FeelTuning.BUSTER_FULL_CHARGE_TICKS)
	var full := _spawn_shot(lab, player, FeelBusterShot.ChargeLevel.FULL, 3)
	full._sync_formation_exit_position()
	full.phase = "flight"
	await _save_view("buster_full_sub_charge.png")
	quit(0)


func _prepare_air_hold(player: FeelPlayer, charge_ticks: int) -> void:
	player._clear_attack()
	player._clear_buster_charge()
	player.attack_data = FeelTuning.SABER_ATTACKS[0].duplicate()
	player.attack_data["label"] = "saber-air-hold"
	player.saber_attack_family = "context"
	player.air_saber_phase = "hold"
	player.saber_visual_kind = "saber_air_hold"
	player.saber_visual_tick = 6
	player.saber_visual_ticks_remaining = 1
	player.saber_pending = true
	player.saber_hold_ticks = charge_ticks
	player.state = "jump"
	player.velocity = Vector2(0, -80)
	player.queue_redraw()


func _prepare_buster_player(player: FeelPlayer, charge_ticks: int) -> void:
	player._clear_attack()
	player.buster_pending = true
	player.buster_hold_ticks = charge_ticks
	player.buster_visual_motion_kind = "air"
	player.buster_visual_tick = 2
	player.buster_visual_ticks_remaining = 1
	player.state = "jump"
	player.velocity = Vector2(0, -80)
	player.queue_redraw()


func _spawn_shot(lab: Node, player: FeelPlayer, level: int, tick: int) -> FeelBusterShot:
	var shot := BUSTER_SHOT.new() as FeelBusterShot
	shot.charge_level = level
	shot.direction = player.facing
	shot.shooter = player
	shot.launch_kind = "air"
	shot.muzzle_offset = player.buster_muzzle_local_position(shot.launch_kind, shot.direction)
	shot.position = player.position + shot.muzzle_offset
	lab.get_node("Actors").add_child(shot)
	shot.set_physics_process(false)
	shot.visual_tick = tick
	shot._sync_formation_position()
	shot.queue_redraw()
	return shot


func _save_view(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := ProjectSettings.globalize_path("res://screenshots/combat_charge/%s" % filename)
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var error := image.save_png(output)
	if error != OK:
		push_error("Could not save screenshot: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURED: ", output)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame
