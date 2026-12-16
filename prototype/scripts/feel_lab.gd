extends Node2D

const PLAYER := preload("res://scripts/player.gd")
const DUMMY := preload("res://scripts/training_dummy.gd")
const CLASSIC_ENEMY := preload("res://scripts/rmz_classic_enemy.gd")
const ROOM_DOOR := preload("res://scripts/room_door.gd")
const SCRAP_BEHEMOTH := preload("res://scripts/scrap_behemoth.gd")
const DEBUG_HUD := preload("res://scripts/debug_hud.gd")
const FERRIC_HUD := preload("res://scripts/ferric_hud.gd")
const SETTINGS_MENU := preload("res://scripts/settings_menu.gd")
const COLLISION_OVERLAY := preload("res://scripts/collision_debug_overlay.gd")
const TILE_TEXTURE := preload("res://assets/cc0/sci_fi_tiles/sheet.png")

const VIEW_WIDTH := 240.0
const ROOM_COUNT := 4
const WORLD_WIDTH := VIEW_WIDTH * ROOM_COUNT
const LOW_TUNNEL_RECT := Rect2(648, 88, 40, 29)
const BOSS_TRIGGER_POSITION := Vector2(756, 104)
const BOSS_ARENA_LEFT := 748.0
const BOSS_ARENA_RIGHT := 940.0
const BOSS_ENTRY_X := BOSS_ARENA_LEFT - 12.0

var platforms: Array[Rect2] = []
var hazards: Array[Rect2] = []
var classic_enemies: Array[RmzClassicEnemy] = []
var patrol_enemies: Array[RmzClassicEnemy] = []
var doors: Array[RoomDoor] = []
var player: FeelPlayer
var dummy: TrainingDummy
var boss: ScrapBehemoth
var boss_trigger: Area2D
var hud: FeelDebugHud
var boss_hud: FerricHud
var settings_menu: SettingsMenu
var collision_overlay: CollisionDebugOverlay
var camera: Camera2D
var boss_started := false
var boss_defeated := false
var boss_retry_pending := false
var boss_health_current := 0
var boss_health_max := ScrapBehemoth.MAX_HP
var manual_paused := false
var hitstop_ticks := 0
var visual_time := 0.0
var _draw_left := 0.0
var _draw_right := VIEW_WIDTH


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.STAGE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configure_input_map()
	camera = $Camera2D
	_build_world()
	_spawn_actors()
	_build_interface()
	_build_collision_overlay()
	get_node("/root/SessionService").register_stage.call_deferred(self)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not get_tree().paused:
		for area: Area2D in get_tree().get_nodes_in_group("feel_lab_hazard"):
			for body in area.get_overlapping_bodies():
				if body is FeelPlayer and body.invulnerable_ticks == 0:
					_on_hazard_body_entered(body, area.global_position)
	if hitstop_ticks > 0:
		if not manual_paused:
			player.buffer_hitstop_input()
		hitstop_ticks -= 1
		if hitstop_ticks == 0 and not manual_paused:
			get_tree().paused = false
	if is_instance_valid(player):
		if boss_started and not boss_defeated:
			if player.death_ticks > 0:
				boss_retry_pending = true
			elif boss_retry_pending:
				_reset_boss_encounter()
		elif not boss_defeated and is_instance_valid(boss_trigger) and boss_trigger.monitoring and player.global_position.x >= BOSS_ENTRY_X:
			# Area overlap state can lag one frame after a debug teleport. The position
			# gate keeps ordinary entry and retry behavior deterministic as well.
			call_deferred("_start_boss_encounter")
		camera.position = Vector2(clampf(roundf(player.position.x), VIEW_WIDTH * 0.5, WORLD_WIDTH - VIEW_WIDTH * 0.5), 80.0)


func _process(delta: float) -> void:
	if not get_tree().paused:
		visual_time = fmod(visual_time + delta, 60.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hitboxes") and not event.is_echo():
		if not (is_instance_valid(settings_menu) and settings_menu.is_menu_open()) and is_instance_valid(collision_overlay):
			collision_overlay.toggle()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if is_instance_valid(settings_menu) and settings_menu.is_menu_open():
			return
		_open_settings_menu()
		get_viewport().set_input_as_handled()


func _build_world() -> void:
	platforms = [
		Rect2(-64, 140, 302, 32),
		Rect2(270, 140, 498, 32),
		Rect2(768, 140, 192, 32),
		Rect2(102, 92, 52, 8),
		Rect2(182, 74, 12, 66),
		Rect2(238, 96, 45, 8),
		Rect2(304, 82, 12, 58),
		Rect2(358, 56, 12, 84),
		Rect2(414, 94, 72, 12),
		Rect2(520, 116, 32, 24),
		Rect2(566, 96, 32, 8),
		Rect2(612, 76, 32, 8),
		LOW_TUNNEL_RECT,
	]
	# Hazard Rect2 values describe the visible spike beds. Collision polygons are
	# generated from the same eight-pixel teeth, so their tips and damage agree.
	hazards = [
		Rect2(238, 140, 32, 20),
		Rect2(488, 140, 24, 20),
	]
	for rect in platforms:
		_add_static_platform(rect)
	for rect in hazards:
		_add_hazard(rect)
	_add_static_platform(Rect2(-72, 0, 8, 160))
	_add_static_platform(Rect2(960, 0, 8, 160))
	_spawn_boss_room_components()
	_add_tile_accents()


func _spawn_actors() -> void:
	player = PLAYER.new()
	player.position = Vector2(42, 125)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(player)
	player.respawned.connect(_on_player_respawned)

	dummy = DUMMY.new()
	dummy.position = Vector2(704, 127)
	dummy.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(dummy)

	_spawn_classic_enemy(RmzClassicEnemy.Kind.BATRING, Vector2(452, 67), -1, 0.0)
	_spawn_classic_enemy(RmzClassicEnemy.Kind.PANTHEON_HUNTER, Vector2(536, 116), 1, 8.0)
	_spawn_classic_enemy(RmzClassicEnemy.Kind.METTAUR, Vector2(610, 140), -1, 0.0)


func _build_interface() -> void:
	hud = DEBUG_HUD.new()
	$Interface.add_child(hud)
	player.telemetry_updated.connect(hud.update_telemetry)
	player.health_changed.connect(hud.update_health)
	player.attack_landed.connect(_on_saber_hit)
	dummy.status_changed.connect(hud.update_dummy)
	hud.update_health(player.hp, FeelTuning.MAX_HP)
	hud.update_dummy(dummy.hp, TrainingDummy.MAX_HP, "-")

	# The lab keeps its dense telemetry HUD, while the second layer presents the
	# original-style player/Boss gauges used by the playable slice.
	boss_hud = FERRIC_HUD.new()
	boss_hud.debug_input_enabled = false
	$Interface.add_child(boss_hud)
	player.telemetry_updated.connect(boss_hud.update_telemetry)
	player.health_changed.connect(boss_hud.update_health)
	boss_hud.update_health(player.hp, FeelTuning.MAX_HP)
	boss_hud.set_boss_active(false)
	settings_menu = SETTINGS_MENU.new()
	settings_menu.position = Vector2.ZERO
	settings_menu.size = Vector2(240, 160)
	settings_menu.bind_settings(get_node_or_null("/root/SettingsService"))
	settings_menu.close_requested.connect(_on_settings_menu_close_requested)
	$Interface.add_child(settings_menu)


func _build_collision_overlay() -> void:
	collision_overlay = COLLISION_OVERLAY.new()
	collision_overlay.name = "CollisionDebugOverlay"
	add_child(collision_overlay)
	collision_overlay.bind_player(player)


func _open_settings_menu() -> void:
	if not is_instance_valid(settings_menu):
		return
	manual_paused = true
	get_tree().paused = true
	hud.paused = false
	boss_hud.paused = false
	settings_menu.open_menu()


func _on_settings_menu_close_requested() -> void:
	manual_paused = false
	if is_instance_valid(player):
		player.suppress_menu_close_inputs_until_released()
	if is_instance_valid(hud):
		hud.paused = false
	if is_instance_valid(boss_hud):
		boss_hud.paused = false
	get_tree().paused = hitstop_ticks > 0


func _on_saber_hit(label: String) -> void:
	hud.report_hit(label)
	hitstop_ticks = maxi(hitstop_ticks, FeelTuning.hitstop_for(label))
	get_tree().paused = true


func _on_player_respawned() -> void:
	if boss_started and not boss_defeated:
		_reset_boss_encounter()


func _spawn_classic_enemy(kind: RmzClassicEnemy.Kind, at_position: Vector2, direction: int, distance: float) -> RmzClassicEnemy:
	var enemy := CLASSIC_ENEMY.new() as RmzClassicEnemy
	enemy.kind = kind
	enemy.position = at_position
	enemy.initial_direction = direction
	enemy.patrol_distance = distance
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(enemy)
	enemy.set_player_target(player)
	classic_enemies.append(enemy)
	if kind != RmzClassicEnemy.Kind.BATRING:
		patrol_enemies.append(enemy)
	return enemy


func _spawn_boss_room_components() -> void:
	var entry_door := ROOM_DOOR.new() as RoomDoor
	entry_door.position = Vector2(732, 108)
	entry_door.door_size = Vector2(12, 64)
	entry_door.starts_open = true
	entry_door.process_mode = Node.PROCESS_MODE_PAUSABLE
	$World.add_child(entry_door)

	var exit_door := ROOM_DOOR.new() as RoomDoor
	exit_door.position = Vector2(952, 108)
	exit_door.door_size = Vector2(12, 64)
	exit_door.starts_open = false
	exit_door.process_mode = Node.PROCESS_MODE_PAUSABLE
	$World.add_child(exit_door)
	doors.assign([entry_door, exit_door])

	boss_trigger = Area2D.new()
	boss_trigger.name = "BossTrigger"
	boss_trigger.position = BOSS_TRIGGER_POSITION
	boss_trigger.collision_layer = 0
	boss_trigger.collision_mask = 2
	boss_trigger.monitoring = true
	boss_trigger.monitorable = false
	var trigger_shape := RectangleShape2D.new()
	trigger_shape.size = Vector2(24, 72)
	var trigger_collision := CollisionShape2D.new()
	trigger_collision.shape = trigger_shape
	boss_trigger.add_child(trigger_collision)
	boss_trigger.body_entered.connect(_on_boss_trigger_entered)
	$World.add_child(boss_trigger)


func _on_boss_trigger_entered(body: Node2D) -> void:
	# Rearming the Area after a teleport can deliver one stale overlap from the
	# previous physics frame. Only a body still approaching the arena may start it.
	if body == player and body.global_position.x >= BOSS_ENTRY_X:
		# PhysicsServer is still flushing Area2D queries in this callback. Spawning
		# the Boss on the deferred boundary lets its collision nodes initialize cleanly.
		call_deferred("_start_boss_encounter")


func _start_boss_encounter() -> void:
	if boss_started or boss_defeated:
		return
	boss_started = true
	boss_retry_pending = false
	if is_instance_valid(boss_trigger):
		boss_trigger.set_deferred("monitoring", false)
	if not doors.is_empty():
		doors[0].close_door()

	boss = SCRAP_BEHEMOTH.new() as ScrapBehemoth
	boss.position = Vector2(872, 125)
	boss.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(boss)
	boss.set_player_target(player)
	boss.configure_arena(BOSS_ARENA_LEFT, BOSS_ARENA_RIGHT, false)
	boss.health_changed.connect(_on_boss_health_changed)
	boss.armor_changed.connect(_on_boss_armor_changed)
	boss.defeated.connect(_on_boss_defeated)
	boss.tree_exited.connect(_on_boss_tree_exited)
	boss_health_current = boss.hp
	boss_health_max = ScrapBehemoth.MAX_HP
	if is_instance_valid(boss_hud):
		boss_hud.update_boss_health(boss_health_current, boss_health_max)
		boss_hud.update_boss_armor(boss.armor_plates)
		boss_hud.set_boss_active(true)
		boss_hud.show_banner("SCRAP BEHEMOTH", 72)


func _reset_boss_encounter() -> void:
	boss_retry_pending = false
	boss_started = false
	if is_instance_valid(boss):
		boss.queue_free()
	boss = null
	for projectile in get_tree().get_nodes_in_group("scrap_projectile"):
		projectile.queue_free()
	if not doors.is_empty():
		doors[0].open_door()
	if doors.size() > 1:
		doors[1].close_door()
	if is_instance_valid(boss_trigger):
		call_deferred("_rearm_boss_trigger")
	if is_instance_valid(boss_hud):
		boss_hud.set_boss_active(false)
		boss_hud.show_banner("RETRY", 36)


func _rearm_boss_trigger() -> void:
	# Let the respawn teleport reach PhysicsServer before the Area watches again;
	# otherwise its previous arena overlap can immediately spawn a replacement Boss.
	await get_tree().physics_frame
	if is_inside_tree() and is_instance_valid(boss_trigger) and not boss_started and not boss_defeated:
		boss_trigger.set_deferred("monitoring", true)


func _on_boss_health_changed(current: int, maximum: int) -> void:
	boss_health_current = current
	boss_health_max = maximum
	if is_instance_valid(boss_hud):
		boss_hud.update_boss_health(current, maximum)


func _on_boss_armor_changed(current: int, _maximum: int = ScrapBehemoth.MAX_ARMOR_PLATES) -> void:
	if is_instance_valid(boss_hud):
		boss_hud.update_boss_armor(current)


func _on_boss_defeated(_defeated_boss: ScrapBehemoth) -> void:
	boss_defeated = true
	for door in doors:
		door.open_door()
	if is_instance_valid(boss_hud):
		boss_hud.show_banner("TEST COMPLETE", 90)


func _on_boss_tree_exited() -> void:
	if is_instance_valid(boss_hud):
		boss_hud.set_boss_active(false)


func _add_static_platform(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	$World.add_child(body)


func _add_hazard(rect: Rect2) -> void:
	var area := Area2D.new()
	area.name = "SpikeHazard"
	area.position = rect.position
	area.collision_layer = 16
	area.collision_mask = 2
	area.monitoring = true
	area.monitorable = false
	area.set_meta("visual_rect", rect)
	area.set_meta("damage_bounds", Rect2(rect.position + Vector2(0, -8), Vector2(rect.size.x, 8)))
	var tooth_count := floori(rect.size.x / 8.0)
	for tooth in tooth_count:
		var left_x := float(tooth * 8)
		var collision := CollisionPolygon2D.new()
		collision.polygon = PackedVector2Array([
			Vector2(left_x, 0),
			Vector2(left_x + 4, -8),
			Vector2(left_x + 8, 0),
		])
		area.add_child(collision)
	area.body_entered.connect(_on_hazard_body_entered.bind(rect.get_center()))
	area.add_to_group("feel_lab_hazard")
	$World.add_child(area)


func _on_hazard_body_entered(body: Node2D, source_position: Vector2) -> void:
	if body.has_method("take_damage"):
		body.call("take_damage", 4, source_position, "hazard")


func _add_tile_accents() -> void:
	for platform_index in platforms.size():
		var rect := platforms[platform_index]
		if rect.size.y < 12.0:
			continue
		var count := ceili(rect.size.x / 16.0)
		for tile_index in count:
			var sprite := Sprite2D.new()
			sprite.texture = TILE_TEXTURE
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.region_enabled = true
			var source_x := float((platform_index % 6) * 64)
			sprite.region_rect = Rect2(source_x, 0, 16, 16)
			sprite.position = Vector2(rect.position.x + tile_index * 16.0 + 8.0, rect.position.y + 8.0)
			sprite.modulate = Color(0.72, 0.76, 0.84, 0.34)
			$World.add_child(sprite)


func _configure_input_map() -> void:
	var settings := get_node_or_null("/root/SettingsService")
	if settings != null and settings.has_method("apply_input_map"):
		settings.call("apply_input_map")


func _draw() -> void:
	var camera_x := camera.position.x if is_instance_valid(camera) else VIEW_WIDTH * 0.5
	_draw_left = camera_x - VIEW_WIDTH * 0.5 - 16.0
	_draw_right = camera_x + VIEW_WIDTH * 0.5 + 16.0
	_draw_far_facility(camera_x)
	_draw_wall_systems()
	_draw_platforms_and_hazards()
	_draw_near_framework(camera_x)


func _draw_far_facility(camera_x: float) -> void:
	# These structures move at roughly a quarter of camera speed to keep the route readable.
	draw_rect(Rect2(-64, 0, WORLD_WIDTH + 128, 160), Color(0.026, 0.033, 0.047), true)
	var far_shift := roundf(camera_x * 0.74)
	draw_rect(Rect2(-512 + far_shift, 18, 1536, 4), Color(0.055, 0.074, 0.091), true)
	draw_rect(Rect2(-512 + far_shift, 23, 1536, 2), Color(0.10, 0.16, 0.18, 0.45), true)

	for structure_index in range(-6, 13):
		var structure_x := float(structure_index * 112 - 42) + far_shift
		if not _visible_span(structure_x, 48):
			continue
		var tall := posmod(structure_index, 3) == 0
		var top_y := 28.0 if tall else 42.0
		var width := 42.0 if tall else 32.0
		draw_rect(Rect2(structure_x, top_y, width, 108.0 - top_y), Color(0.038, 0.051, 0.066), true)
		draw_rect(Rect2(structure_x + 4, top_y + 7, width - 8, 2), Color(0.10, 0.16, 0.18, 0.52), true)
		draw_rect(Rect2(structure_x + 7, top_y + 15, width - 14, 48), Color(0.022, 0.030, 0.043), true)
		draw_line(Vector2(structure_x + 3, 132), Vector2(structure_x + width - 4, top_y), Color(0.09, 0.13, 0.16, 0.48), 2.0, false)
		for slit_index in 3:
			var slit_y := top_y + 18.0 + float(slit_index * 13)
			draw_rect(Rect2(structure_x + 10, slit_y, width - 20, 2), Color(0.08, 0.20, 0.21, 0.34), true)

	var skyline_shift := roundf(camera_x * 0.58)
	for truss_index in range(-4, 10):
		var truss_x := float(truss_index * 144) + skyline_shift
		if not _visible_span(truss_x - 2, 32):
			continue
		draw_line(Vector2(truss_x, 20), Vector2(truss_x + 28, 72), Color(0.06, 0.083, 0.10), 3.0, false)
		draw_line(Vector2(truss_x + 28, 20), Vector2(truss_x, 72), Color(0.06, 0.083, 0.10), 3.0, false)


func _draw_wall_systems() -> void:
	# Midground panel rhythm stays quiet behind collision edges and actors.
	for panel_x in range(-32, int(WORLD_WIDTH), 32):
		if not _visible_span(panel_x, 32):
			continue
		var panel_index := panel_x / 32 as int
		var alternate := panel_index % 2 == 0
		var panel_color := Color(0.057, 0.073, 0.094) if alternate else Color(0.044, 0.058, 0.077)
		draw_rect(Rect2(panel_x, 20, 30, 112), panel_color, true)
		draw_rect(Rect2(panel_x + 2, 21, 1, 109), Color(0.10, 0.13, 0.16), true)
		draw_rect(Rect2(panel_x + 5, 28, 20, 2), Color(0.14, 0.23, 0.24, 0.62), true)
		draw_rect(Rect2(panel_x + 13, 39, 4, 67), Color(0.06, 0.31, 0.30, 0.42), true)
		draw_rect(Rect2(panel_x + 6, 119, 18, 3), Color(0.025, 0.034, 0.046), true)
		draw_rect(Rect2(panel_x + 6, 124, 2, 2), Color(0.16, 0.20, 0.23), true)
		draw_rect(Rect2(panel_x + 22, 124, 2, 2), Color(0.16, 0.20, 0.23), true)

	for grid_y in range(48, 140, 16):
		draw_line(Vector2(-64, grid_y), Vector2(WORLD_WIDTH, grid_y), Color(0.18, 0.28, 0.30, 0.11), 1.0, false)

	_draw_conduit(Vector2(-64, 46), Vector2(WORLD_WIDTH + 64, 46), Color(0.10, 0.25, 0.27))
	for conduit_x in [26.0, 166.0, 342.0, 502.0, 662.0, 822.0, 934.0]:
		_draw_conduit(Vector2(conduit_x, 20), Vector2(conduit_x, 132), Color(0.12, 0.20, 0.24))

	# Coolant pulses and status lamps are the only saturated background elements.
	var pulse_x := fmod(visual_time * 22.0, WORLD_WIDTH + 56.0) - 28.0
	draw_rect(Rect2(roundf(pulse_x), 45, 7, 2), Color(0.19, 0.69, 0.64, 0.62), true)
	draw_rect(Rect2(roundf(fmod(pulse_x + 384.0, WORLD_WIDTH + 56.0) - 28.0), 45, 4, 2), Color(0.41, 0.87, 0.77, 0.38), true)

	var fan_centers := [Vector2(76, 78), Vector2(222, 66), Vector2(394, 78), Vector2(554, 66), Vector2(714, 78), Vector2(874, 68)]
	for fan_index in fan_centers.size():
		_draw_vent_fan(fan_centers[fan_index], visual_time * (0.75 if fan_index % 2 == 0 else -0.55) + float(fan_index))

	var lamp_positions := [Vector2(54, 35), Vector2(132, 35), Vector2(258, 35), Vector2(448, 35), Vector2(584, 35), Vector2(734, 35), Vector2(834, 35), Vector2(926, 35)]
	for lamp_index in lamp_positions.size():
		var lit := (floori(visual_time * 4.0) + lamp_index * 3) % 12 < 8
		_draw_status_lamp(lamp_positions[lamp_index], lit, lamp_index % 3 == 0)

	# Localized warning circuits keep both spike beds readable without widening damage.
	var warning_on := floori(visual_time * 6.0) % 6 < 4
	for hazard in hazards:
		_draw_status_lamp(Vector2(hazard.get_center().x, 122), warning_on, true)
		for stripe_index in floori(hazard.size.x / 8.0):
			var stripe_x := hazard.position.x + 1.0 + float(stripe_index * 8)
			draw_line(Vector2(stripe_x, 136), Vector2(stripe_x + 6, 130), Color(0.43, 0.19, 0.10, 0.62), 2.0, false)

	# The final screen reads as a sealed combat bay before its doors move.
	draw_rect(Rect2(744, 24, 200, 3), Color(0.16, 0.050, 0.055), true)
	for bay_x in range(760, 944, 24):
		if not _visible_span(bay_x, 14):
			continue
		draw_rect(Rect2(bay_x, 29, 12, 2), Color(0.49, 0.13, 0.12, 0.66), true)
		draw_line(Vector2(bay_x + 6, 33), Vector2(bay_x + 6, 126), Color(0.30, 0.10, 0.12, 0.20), 1.0, false)


func _draw_conduit(start: Vector2, finish: Vector2, fill: Color) -> void:
	if not _visible_span(minf(start.x, finish.x) - 4, absf(finish.x - start.x) + 8):
		return
	draw_line(start, finish, Color(0.018, 0.025, 0.035), 7.0, false)
	draw_line(start, finish, fill, 4.0, false)
	draw_line(start + Vector2(0, -1), finish + Vector2(0, -1), Color(0.22, 0.35, 0.36, 0.22), 1.0, false)


func _draw_vent_fan(center: Vector2, angle: float) -> void:
	if not _visible_span(center.x - 13, 26):
		return
	draw_rect(Rect2(center - Vector2(12, 12), Vector2(24, 24)), Color(0.027, 0.037, 0.050), true)
	draw_rect(Rect2(center - Vector2(10, 10), Vector2(20, 20)), Color(0.08, 0.11, 0.14), false, 2.0)
	draw_arc(center, 8.0, 0.0, TAU, 20, Color(0.12, 0.22, 0.23, 0.68), 2.0, false)
	for blade_index in 4:
		var blade_angle := angle + float(blade_index) * PI * 0.5
		var blade_root := center + Vector2.RIGHT.rotated(blade_angle) * 2.0
		var blade_tip := center + Vector2.RIGHT.rotated(blade_angle + 0.35) * 7.0
		draw_line(blade_root.round(), blade_tip.round(), Color(0.13, 0.30, 0.30, 0.72), 3.0, false)
	draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), Color(0.24, 0.44, 0.42), true)


func _draw_status_lamp(position: Vector2, lit: bool, warning: bool) -> void:
	if not _visible_span(position.x - 5, 10):
		return
	draw_rect(Rect2(position - Vector2(4, 3), Vector2(8, 6)), Color(0.018, 0.025, 0.035), true)
	draw_rect(Rect2(position - Vector2(2, 1), Vector2(4, 2)), Color(0.89, 0.27, 0.15) if warning and lit else Color(0.20, 0.78, 0.67) if lit else Color(0.12, 0.18, 0.19), true)
	draw_rect(Rect2(position + Vector2(-3, 4), Vector2(6, 1)), Color(0.13, 0.18, 0.21), true)


func _draw_platforms_and_hazards() -> void:
	for rect in platforms:
		if not _visible_span(rect.position.x, rect.size.x):
			continue
		draw_rect(rect, Color(0.095, 0.115, 0.15), true)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, minf(3.0, rect.size.y))), Color(0.31, 0.82, 0.70), true)
		draw_line(rect.position + Vector2(0, 3), Vector2(rect.end.x, rect.position.y + 3), Color(0.11, 0.31, 0.31), 1.0, false)
		draw_line(rect.position + Vector2(0, rect.size.y - 1), rect.end - Vector2(0, 1), Color(0.46, 0.18, 0.23), 1.0, false)
		if rect.size.y >= 16.0:
			for rib_x in range(int(rect.position.x + 8.0), int(rect.end.x), 16):
				if not _visible_span(rib_x - 6, 8):
					continue
				draw_line(Vector2(rib_x, rect.position.y + 5), Vector2(rib_x - 5, rect.end.y - 3), Color(0.13, 0.16, 0.21), 2.0, false)

	# Mark the only intentional low passage from both approaches.
	for side in [-1, 1]:
		for n in 2:
			var point := Vector2(668 + side * (23 + 6*n), 128)
			draw_polyline(PackedVector2Array([point + Vector2(side*3,-4),point,point + Vector2(side*3,4)]), Color("ffc15e"), 2)
	for rect in hazards:
		if not _visible_span(rect.position.x, rect.size.x):
			continue
		var tooth_count := floori(rect.size.x / 8.0)
		for tooth in tooth_count:
			var left := rect.position + Vector2(tooth * 8.0, 0)
			draw_colored_polygon(PackedVector2Array([left, left + Vector2(4, -8), left + Vector2(8, 0)]), Color(0.98, 0.57, 0.14))
			draw_line(left + Vector2(4, -7), left + Vector2(7, -1), Color(1.0, 0.83, 0.33), 1.0, false)

	# Distinct gate colors preserve screenshot landmarks without adding labels.
	_draw_gate_marker(Rect2(174, 42, 28, 6), Color(0.91, 0.15, 0.20))
	_draw_gate_marker(Rect2(296, 28, 82, 5), Color(0.23, 0.83, 0.76))
	_draw_gate_marker(Rect2(410, 90, 52, 4), Color(0.96, 0.69, 0.18))
	_draw_gate_marker(Rect2(678, 104, 52, 4), Color(0.51, 0.71, 0.94))
	_draw_gate_marker(Rect2(766, 48, 168, 4), Color(0.88, 0.23, 0.19))

	# Thin background dividers make the four-screen progression scannable without
	# acting as collision walls.
	for divider_x in [240.0, 480.0, 720.0]:
		draw_rect(Rect2(divider_x - 1, 20, 2, 112), Color(0.21, 0.46, 0.45, 0.36), true)


func _draw_gate_marker(rect: Rect2, color: Color) -> void:
	if not _visible_span(rect.position.x - 2, rect.size.x + 4):
		return
	draw_rect(Rect2(rect.position - Vector2(2, 2), rect.size + Vector2(4, 4)), Color(0.027, 0.035, 0.048), true)
	draw_rect(rect, color, true)
	draw_rect(Rect2(rect.position + Vector2(3, 1), Vector2(maxf(0.0, rect.size.x - 6.0), 1)), Color(1.0, 1.0, 1.0, 0.22), true)


func _draw_near_framework(camera_x: float) -> void:
	# Camera-relative edge framing implies a nearer layer but never crosses the play lane.
	var left := roundf(camera_x - VIEW_WIDTH * 0.5)
	var right := left + VIEW_WIDTH
	var frame_color := Color(0.020, 0.027, 0.038, 0.92)
	var edge_color := Color(0.13, 0.20, 0.22, 0.72)
	draw_rect(Rect2(left, 16, 3, 116), frame_color, true)
	draw_rect(Rect2(right - 3, 16, 3, 116), frame_color, true)
	draw_rect(Rect2(left, 16, 30, 4), frame_color, true)
	draw_rect(Rect2(right - 30, 16, 30, 4), frame_color, true)
	draw_line(Vector2(left + 3, 20), Vector2(left + 18, 38), edge_color, 2.0, false)
	draw_line(Vector2(right - 3, 20), Vector2(right - 18, 38), edge_color, 2.0, false)
	draw_rect(Rect2(left + 1, 58, 2, 16), Color(0.19, 0.42, 0.40, 0.60), true)
	draw_rect(Rect2(right - 3, 92, 2, 16), Color(0.41, 0.18, 0.22, 0.70), true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(settings_menu) and get_tree().current_scene == self and not get_tree().paused:
		_open_settings_menu()


func _visible_span(left: float, width: float) -> bool:
	return left <= _draw_right and left + width >= _draw_left
