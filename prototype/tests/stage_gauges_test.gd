extends SceneTree

# Run with a real renderer at the default integer window scale for pixel checks.
const GREEN := Color("62ff83")
const YELLOW := Color("ffff52")
const EMPTY := Color("080808")
var checks := 0
var failures := 0
var pixel_checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("HUD " + label)


func _settle(ticks := 3) -> void:
	for i in ticks:
		await physics_frame


func _check_pixels(player_hp: int, boss_hp := -1) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var scale := frame.get_width() / 240
	_check(scale >= 1 and frame.get_size() == Vector2i(240,160) * scale, "integer viewport")
	for point in 16:
		_sample(frame, scale, 7, point, GREEN if point < player_hp else EMPTY)
	if boss_hp >= 0:
		for point in 32:
			var color := GREEN if point + 32 < boss_hp else YELLOW if point < boss_hp else EMPTY
			_sample(frame, scale, 231, point, color)


func _sample(frame: Image, scale: int, x: int, point: int, color: Color) -> void:
	var pos := Vector2i(x, 78 - 2 * point) * scale
	pixel_checks += 1
	_check(frame.get_pixelv(pos).to_html(false) == color.to_html(false), "point %d at %s" % [point, pos])


func _run() -> void:
	root.get_node("SessionService").save_path = "user://stage_gauges_test.json"
	change_scene_to_file("res://scenes/repair_lab.tscn")
	await scene_changed
	await _settle()
	var stage := current_scene
	var gauge: Control = stage.gauges
	_check(gauge._hud_atlas != null and gauge.get_parent() is CanvasLayer, "atlas and screen anchoring")
	_check(gauge.player_hp == 16 and not gauge.boss_active, "start without boss")
	await _check_pixels(16)
	var settings := root.get_node("SettingsService")
	var loadout: String = settings.get_active_loadout()
	var primary: String = stage.player.equipped_weapon("main")
	var secondary: String = stage.player.equipped_weapon("sub")
	settings.set_loadout_weapon(loadout, "main", secondary)
	stage.player.take_damage(7, stage.player.position + Vector2.RIGHT)
	await _settle()
	_check(gauge.main_weapon == secondary and gauge.sub_weapon == primary, "swapped icons")
	_check(gauge.player_hp == 9, "player damaged")
	await _check_pixels(9)
	settings.set_loadout_weapon(loadout, "main", primary)
	stage.player.heal(3)
	await _settle()
	_check(gauge.player_hp == 12 and gauge.main_weapon == primary, "heal and restore loadout")
	stage._enter(14)
	await _settle()
	_check(gauge.boss_active and gauge.boss_hp == 36 and gauge.boss_armor == -1, "factory boss without plates")
	await _check_pixels(16,36)
	for hp in [33,32,31]:
		stage.boss.take_damage(stage.boss.hp - hp, stage.player.position, "buster")
		await _settle(9)
		_check(gauge.boss_hp == hp, "damage across stock boundary %d" % hp)
		await _check_pixels(16,hp)
	Input.action_press("reset_lab")
	await physics_frame
	await physics_frame
	Input.action_release("reset_lab")
	await _settle()
	_check(stage.retries == 1 and stage.gauges == gauge and gauge.boss_hp == 36, "retry reuses HUD and resets boss")
	await _check_pixels(16,36)
	gauge._hud_atlas = null
	gauge.queue_redraw()
	await _check_pixels(16,36)
	stage.boss.take_damage(36, stage.player.position, "buster")
	await _settle()
	_check(stage.clear and not gauge.boss_active, "no boss meter on clear")

	change_scene_to_file("res://scenes/foundry.tscn")
	await scene_changed
	await _settle()
	stage = current_scene
	_check(not stage.gauges.boss_active, "foundry outside arena")
	stage.relays = 3
	stage.player.position = Vector2(1723,125)
	await _settle()
	_check(stage.gauges.boss_active and stage.gauges.boss_armor == 4, "foundry armor")
	await _check_pixels(16,32)
	stage.boss.armor_plates = 2
	await _settle()
	_check(stage.gauges.boss_armor == 2, "armor changes")
	stage._show_results()
	_check(not stage.gauges.visible, "no gauge over results")
	paused = false

	change_scene_to_file("res://scenes/skyway.tscn")
	await scene_changed
	await _settle()
	stage = current_scene
	stage.player.take_damage(1, Vector2.ZERO)
	await _settle()
	_check(not stage.gauges.boss_active and stage.gauges.player_hp == 15, "skyway health")
	await _check_pixels(15)
	change_scene_to_file("res://scenes/interaction_lab.tscn")
	await scene_changed
	await _settle()
	stage = current_scene
	stage.player.kill()
	await _settle()
	_check(stage.gauges.player_hp == 0, "training death empties the gauge")
	await _check_pixels(0)
	await scene_changed
	await _settle()
	stage = current_scene
	_check(stage.gauges.player_hp == 16, "training respawn")
	await _check_pixels(16)
	current_scene.queue_free()
	# A fixed-fps test can outrun the audio driver on exit.
	for voice in root.get_node("SoundService").voices:
		voice.stop()
		voice.stream = null
	await _settle(10)
	print("STAGE HUD checks=%d pixels=%d failures=%d" % [checks,pixel_checks,failures])
	quit(1 if failures else 0)
