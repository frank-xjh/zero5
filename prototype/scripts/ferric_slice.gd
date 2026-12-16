extends Node2D

const PLAYER := preload("res://scripts/player.gd")
const CHECKPOINT := preload("res://scripts/checkpoint.gd")
const ROOM_DOOR := preload("res://scripts/room_door.gd")
const CLASSIC_ENEMY := preload("res://scripts/rmz_classic_enemy.gd")
const POLARITY_ANCHOR := preload("res://scripts/polarity_anchor.gd")
const POLARITY_SWITCH := preload("res://scripts/polarity_switch.gd")
const SCRAP_BEHEMOTH := preload("res://scripts/scrap_behemoth.gd")
const FERRIC_HUD := preload("res://scripts/ferric_hud.gd")
const SETTINGS_MENU := preload("res://scripts/settings_menu.gd")
const COLLISION_OVERLAY := preload("res://scripts/collision_debug_overlay.gd")
const TILE_TEXTURE := preload("res://assets/cc0/sci_fi_tiles/sheet.png")

const VIEW_SIZE := Vector2(240, 160)
const ROOM_COUNT := 3
const WORLD_WIDTH := VIEW_SIZE.x * ROOM_COUNT
const ROOM_LABELS := ["MAGNET YARD", "SCRAP ASCENT", "BEHEMOTH BAY"]

var platforms: Array[Rect2] = []
var hazards: Array[Rect2] = []
var doors: Array[Node] = []
var anchors: Array[Node] = []
var polarity_switches: Array[Node] = []
var room_enemies: Array[Node] = []
var player: FeelPlayer
var checkpoint: Node
var boss: Node
var hud: FerricHud
var settings_menu: SettingsMenu
var collision_overlay: CollisionDebugOverlay
var camera: Camera2D
var entrance_anchor: Node
var entrance_switch: Node
var ascent_switch: Node
var boss_switch: Node

var polarity := -1
var current_room := 0
var room_enemies_remaining := 0
var entrance_switch_activated := false
var entrance_anchor_settled := false
var ascent_switch_activated := false
var boss_started := false
var boss_defeated := false
var boss_retry_pending := false
var manual_paused := false
var hitstop_ticks := 0
var visual_time := 0.0


func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.STAGE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_configure_input_map()
	camera = $Camera2D
	_build_world()
	_spawn_stage_components()
	_spawn_player()
	_build_interface()
	_build_collision_overlay()
	get_node("/root/SessionService").register_stage.call_deferred(self)
	_set_polarity(-1, false)
	hud.show_banner(ROOM_LABELS[0])
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not get_tree().paused:
		for area: Area2D in get_tree().get_nodes_in_group("ferric_hazard"):
			for body in area.get_overlapping_bodies():
				if body is FeelPlayer and body.invulnerable_ticks == 0:
					_on_hazard_body_entered(body, area.global_position)
	if hitstop_ticks > 0:
		if not manual_paused:
			player.buffer_hitstop_input()
		hitstop_ticks -= 1
		if hitstop_ticks == 0 and not manual_paused:
			get_tree().paused = false
	if not is_instance_valid(player):
		return
	if boss_started and not boss_defeated:
		if player.death_ticks > 0:
			boss_retry_pending = true
		elif boss_retry_pending:
			_reset_boss_encounter()
	_update_room_from_player()
	var target_x := float(current_room) * VIEW_SIZE.x + VIEW_SIZE.x * 0.5
	camera.position = Vector2(move_toward(camera.position.x, target_x, 10.0), VIEW_SIZE.y * 0.5).round()


func _process(delta: float) -> void:
	if not get_tree().paused:
		visual_time = fmod(visual_time + delta, 60.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hitboxes") and not event.is_echo():
		if not is_instance_valid(settings_menu) or not settings_menu.is_menu_open():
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
		Rect2(-16, 140, 104, 20),
		Rect2(154, 140, 86, 20),
		Rect2(240, 140, 240, 20),
		Rect2(274, 108, 52, 32),
		Rect2(326, 80, 14, 60),
		Rect2(342, 78, 22, 8),
		Rect2(408, 54, 42, 8),
		Rect2(480, 140, 256, 20),
		Rect2(506, 44, 34, 8),
		Rect2(674, 44, 30, 8),
	]
	hazards = [Rect2(88, 151, 66, 18)]
	for rect in platforms:
		_add_static_platform(rect)
	for rect in hazards:
		_add_hazard(rect)
	_add_static_platform(Rect2(-16, 0, 16, 160))
	_add_static_platform(Rect2(720, 0, 16, 160))


func _spawn_stage_components() -> void:
	var first_door := _spawn_door(Vector2(232, 108), false)
	var ascent_door := _spawn_door(Vector2(472, 108), false)
	var exit_door := _spawn_door(Vector2(712, 108), false)
	doors.assign([first_door, ascent_door, exit_door])

	entrance_anchor = _spawn_anchor(Vector2(121, 126), Vector2(-24, 0), Vector2(24, 0), Vector2(42, 8))
	entrance_switch = _spawn_polarity_switch(Vector2(45, 126))
	if entrance_anchor.has_signal("settled"):
		entrance_anchor.connect("settled", Callable(self, "_on_entrance_anchor_settled"))

	_spawn_anchor(Vector2(386, 116), Vector2(0, 0), Vector2(0, -28), Vector2(42, 8))
	ascent_switch = _spawn_polarity_switch(Vector2(441, 40))
	boss_switch = _spawn_polarity_switch(Vector2(526, 126))

	checkpoint = CHECKPOINT.new()
	checkpoint.position = Vector2(262, 125)
	# Keep the 15-pixel-wide standing body between the door and the x=274 ledge.
	checkpoint.spawn_offset = Vector2(-10, 0)
	checkpoint.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(checkpoint)
	checkpoint.activated.connect(_on_checkpoint_activated)

	_spawn_classic_enemy(RmzClassicEnemy.Kind.PANTHEON_HUNTER, Vector2(306, 108), 1, 24.0)
	_spawn_classic_enemy(RmzClassicEnemy.Kind.METTAUR, Vector2(415, 54), -1, 0.0)

	var boss_trigger := Area2D.new()
	boss_trigger.position = Vector2(505, 104)
	boss_trigger.collision_layer = 0
	boss_trigger.collision_mask = 2
	boss_trigger.monitoring = true
	var trigger_shape := RectangleShape2D.new()
	trigger_shape.size = Vector2(22, 72)
	var trigger_collision := CollisionShape2D.new()
	trigger_collision.shape = trigger_shape
	boss_trigger.add_child(trigger_collision)
	boss_trigger.body_entered.connect(_on_boss_trigger_entered)
	$World.add_child(boss_trigger)


func _spawn_player() -> void:
	player = PLAYER.new()
	player.position = Vector2(26, 125)
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(player)
	player.attack_landed.connect(_on_saber_hit)
	player.respawned.connect(_on_player_respawned)


func _build_interface() -> void:
	hud = FERRIC_HUD.new()
	$Interface.add_child(hud)
	player.telemetry_updated.connect(hud.update_telemetry)
	player.health_changed.connect(hud.update_health)
	hud.update_health(player.hp, FeelTuning.MAX_HP)
	hud.update_polarity(polarity)
	hud.update_room(current_room)
	settings_menu = SETTINGS_MENU.new()
	settings_menu.position = Vector2.ZERO
	settings_menu.size = VIEW_SIZE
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
	settings_menu.open_menu()


func _on_settings_menu_close_requested() -> void:
	manual_paused = false
	if is_instance_valid(player):
		player.suppress_menu_close_inputs_until_released()
	if is_instance_valid(hud):
		hud.paused = false
	get_tree().paused = hitstop_ticks > 0


func _spawn_door(at_position: Vector2, starts_open: bool) -> Node:
	var door := ROOM_DOOR.new()
	door.position = at_position
	door.door_size = Vector2(12, 64)
	door.starts_open = starts_open
	door.process_mode = Node.PROCESS_MODE_PAUSABLE
	$World.add_child(door)
	return door


func _spawn_anchor(at_position: Vector2, blue_offset: Vector2, red_offset: Vector2, size: Vector2) -> Node:
	var anchor := POLARITY_ANCHOR.new()
	anchor.position = at_position
	_set_property_if_present(anchor, &"blue_target_offset", blue_offset)
	_set_property_if_present(anchor, &"red_target_offset", red_offset)
	_set_property_if_present(anchor, &"platform_size", size)
	_set_property_if_present(anchor, &"blue_offset", blue_offset)
	_set_property_if_present(anchor, &"red_offset", red_offset)
	_set_property_if_present(anchor, &"negative_offset", blue_offset)
	_set_property_if_present(anchor, &"positive_offset", red_offset)
	_set_property_if_present(anchor, &"body_size", size)
	_set_property_if_present(anchor, &"anchor_size", size)
	anchor.process_mode = Node.PROCESS_MODE_PAUSABLE
	$World.add_child(anchor)
	anchors.append(anchor)
	return anchor


func _spawn_polarity_switch(at_position: Vector2) -> Node:
	var field_switch := POLARITY_SWITCH.new()
	field_switch.position = at_position
	field_switch.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(field_switch)
	if field_switch.has_signal("polarity_requested"):
		field_switch.connect("polarity_requested", Callable(self, "_on_polarity_requested").bind(field_switch))
	polarity_switches.append(field_switch)
	return field_switch


func _spawn_classic_enemy(kind: RmzClassicEnemy.Kind, at_position: Vector2, direction: int, distance: float) -> Node:
	var enemy := CLASSIC_ENEMY.new() as RmzClassicEnemy
	enemy.kind = kind
	enemy.position = at_position
	enemy.initial_direction = direction
	enemy.patrol_distance = distance
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(enemy)
	enemy.set_player_target(player)
	enemy.defeated.connect(_on_room_enemy_defeated)
	room_enemies.append(enemy)
	room_enemies_remaining += 1
	return enemy


func _on_polarity_requested(requested_polarity: int, source: Node) -> void:
	var next_polarity := 1 if requested_polarity >= 0 else -1
	_set_polarity(next_polarity, true)
	if source == entrance_switch:
		entrance_switch_activated = true
	if source == ascent_switch:
		ascent_switch_activated = true
		_update_ascent_gate()
	if source == boss_switch and is_instance_valid(boss) and boss.has_method("apply_polarity"):
		boss.call("apply_polarity", polarity)


func _set_polarity(value: int, announce: bool) -> void:
	polarity = 1 if value >= 0 else -1
	for anchor in anchors:
		if is_instance_valid(anchor) and anchor.has_method("set_polarity"):
			anchor.call("set_polarity", polarity)
	for field_switch in polarity_switches:
		if is_instance_valid(field_switch) and field_switch.has_method("set_polarity"):
			field_switch.call("set_polarity", polarity)
	if is_instance_valid(hud):
		hud.update_polarity(polarity)
		if announce:
			hud.show_banner("RED +" if polarity > 0 else "BLUE -", 30)


func _on_entrance_anchor_settled(_anchor: Node = null, _settled_polarity: int = 0) -> void:
	if not entrance_switch_activated:
		return
	entrance_anchor_settled = true
	if doors.size() > 0:
		doors[0].call("open_door")


func _on_room_enemy_defeated(_enemy: Node) -> void:
	room_enemies_remaining = maxi(0, room_enemies_remaining - 1)
	_update_ascent_gate()


func _update_ascent_gate() -> void:
	if ascent_switch_activated and room_enemies_remaining == 0 and doors.size() > 1:
		doors[1].call("open_door")
		if is_instance_valid(hud):
			hud.show_banner("ROUTE CLEAR", 42)


func _on_checkpoint_activated(_checkpoint: Node, _player: Node2D, _respawn_position: Vector2) -> void:
	if is_instance_valid(hud):
		hud.report_checkpoint()


func _on_player_respawned() -> void:
	if boss_started and not boss_defeated:
		_reset_boss_encounter()


func _on_boss_trigger_entered(body: Node2D) -> void:
	if body == player:
		_start_boss_encounter()


func _start_boss_encounter() -> void:
	if boss_started or boss_defeated:
		return
	boss_started = true
	boss_retry_pending = false
	if doors.size() > 1:
		doors[1].call("close_door")
	boss = SCRAP_BEHEMOTH.new()
	boss.position = Vector2(648, 126)
	_set_property_if_present(boss, &"arena_left", 498.0)
	_set_property_if_present(boss, &"arena_right", 704.0)
	_set_property_if_present(boss, &"arena_min_x", 498.0)
	_set_property_if_present(boss, &"arena_max_x", 704.0)
	_set_property_if_present(boss, &"target", player)
	_set_property_if_present(boss, &"player_target", player)
	boss.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Actors.add_child(boss)
	if boss.has_method("set_player_target"):
		boss.call("set_player_target", player)
	if boss.has_method("configure_arena"):
		boss.call("configure_arena", 514.0, 690.0, false)
	if boss.has_signal("health_changed"):
		boss.connect("health_changed", Callable(self, "_on_boss_health_changed"))
	if boss.has_signal("armor_changed"):
		boss.connect("armor_changed", Callable(self, "_on_boss_armor_changed"))
	if boss.has_signal("defeated"):
		boss.connect("defeated", Callable(self, "_on_boss_defeated"))
	boss.tree_exited.connect(_on_boss_tree_exited)
	var maximum := ScrapBehemoth.MAX_HP
	var current := int(boss.get("hp")) if _has_property(boss, &"hp") else maximum
	var armor := int(boss.get("armor_plates")) if _has_property(boss, &"armor_plates") else 4
	hud.update_boss_health(current, maximum)
	hud.update_boss_armor(armor)
	hud.set_boss_active(true)
	hud.show_banner("SCRAP BEHEMOTH", 72)


func _reset_boss_encounter() -> void:
	boss_retry_pending = false
	boss_started = false
	if is_instance_valid(boss):
		boss.queue_free()
	boss = null
	for projectile in get_tree().get_nodes_in_group("scrap_projectile"):
		projectile.queue_free()
	hud.set_boss_active(false)
	hud.show_banner("RETRY", 36)
	if doors.size() > 1:
		doors[1].call("open_door")


func _on_boss_health_changed(current: int, maximum: int) -> void:
	hud.update_boss_health(current, maximum)


func _on_boss_armor_changed(segments: int, _maximum: int = 4) -> void:
	hud.update_boss_armor(segments)


func _on_boss_defeated(_defeated_boss: Node = null) -> void:
	boss_defeated = true
	hud.show_banner("BAY SECURED", 90)
	if doors.size() > 2:
		doors[2].call("open_door")


func _on_boss_tree_exited() -> void:
	if is_instance_valid(hud):
		hud.set_boss_active(false)


func _on_saber_hit(label: String) -> void:
	hitstop_ticks = maxi(hitstop_ticks, FeelTuning.hitstop_for(label))
	get_tree().paused = true


func _update_room_from_player() -> void:
	var next_room := clampi(floori(player.global_position.x / VIEW_SIZE.x), 0, ROOM_COUNT - 1)
	if next_room == current_room:
		return
	current_room = next_room
	hud.update_room(current_room)
	hud.show_banner(ROOM_LABELS[current_room], 48)
	if current_room == 1 and doors.size() > 0:
		doors[0].call("close_door")
	elif current_room == 2:
		_start_boss_encounter()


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
	_add_platform_tiles(rect)


func _add_platform_tiles(rect: Rect2) -> void:
	if rect.size.x < 18.0 or rect.size.y < 8.0:
		return
	var count := ceili(rect.size.x / 16.0)
	for tile_index in count:
		var sprite := Sprite2D.new()
		sprite.texture = TILE_TEXTURE
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.region_enabled = true
		var room_variant := clampi(floori(rect.get_center().x / VIEW_SIZE.x), 0, 2)
		sprite.region_rect = Rect2(float(room_variant * 64), 0, 16, 16)
		sprite.position = Vector2(rect.position.x + tile_index * 16.0 + 8.0, rect.position.y + 8.0)
		sprite.modulate = Color(0.66, 0.72, 0.77, 0.50)
		$World.add_child(sprite)


func _add_hazard(rect: Rect2) -> void:
	var area := Area2D.new()
	area.position = rect.get_center()
	area.collision_layer = 16
	area.collision_mask = 2
	area.monitoring = true
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	area.add_child(collision)
	area.body_entered.connect(_on_hazard_body_entered.bind(rect.get_center()))
	area.add_to_group("ferric_hazard")
	$World.add_child(area)


func _on_hazard_body_entered(body: Node2D, source_position: Vector2) -> void:
	if body.has_method("take_damage"):
		body.call("take_damage", FeelTuning.MAX_HP, source_position, "scrap_pit")


func _set_property_if_present(target: Object, property_name: StringName, value: Variant) -> void:
	if _has_property(target, property_name):
		target.set(property_name, value)


func _has_property(target: Object, property_name: StringName) -> bool:
	for property: Dictionary in target.get_property_list():
		if StringName(property.get("name", "")) == property_name:
			return true
	return false


func _configure_input_map() -> void:
	var settings := get_node_or_null("/root/SettingsService")
	if settings != null and settings.has_method("apply_input_map"):
		settings.call("apply_input_map")


func _draw() -> void:
	draw_rect(Rect2(-16, 0, WORLD_WIDTH + 32, VIEW_SIZE.y), Color(0.024, 0.030, 0.041), true)
	for room_index in ROOM_COUNT:
		if _room_visible(room_index):
			_draw_room_shell(room_index)
	if _room_visible(0):
		_draw_magnet_yard()
	if _room_visible(1):
		_draw_scrap_ascent()
	if _room_visible(2):
		_draw_behemoth_bay()
	_draw_hazards()


func _draw_room_shell(room_index: int) -> void:
	var left := float(room_index) * VIEW_SIZE.x
	var panel_a := Color(0.050, 0.061, 0.076)
	var panel_b := Color(0.039, 0.049, 0.064)
	for panel_x in range(int(left), int(left + VIEW_SIZE.x), 32):
		var panel_color := panel_a if (panel_x / 32 as int) % 2 == 0 else panel_b
		draw_rect(Rect2(panel_x + 1, 20, 30, 116), panel_color, true)
		draw_rect(Rect2(panel_x + 4, 25, 22, 2), Color(0.15, 0.22, 0.24, 0.55), true)
		draw_rect(Rect2(panel_x + 7, 31, 2, 82), Color(0.12, 0.34, 0.33, 0.26), true)
		draw_rect(Rect2(panel_x + 24, 31, 2, 82), Color(0.20, 0.13, 0.16, 0.24), true)
	for grid_y in range(44, 140, 16):
		draw_line(Vector2(left, grid_y), Vector2(left + VIEW_SIZE.x, grid_y), Color(0.18, 0.30, 0.30, 0.09), 1.0, false)
	draw_rect(Rect2(left, 16, VIEW_SIZE.x, 5), Color(0.073, 0.091, 0.108), true)
	draw_rect(Rect2(left, 18, VIEW_SIZE.x, 1), Color(0.32, 0.65, 0.58, 0.35), true)
	if room_index > 0:
		draw_rect(Rect2(left - 2, 16, 4, 124), Color(0.10, 0.13, 0.16), true)


func _draw_magnet_yard() -> void:
	for crane_x in [18.0, 176.0]:
		draw_line(Vector2(crane_x, 20), Vector2(crane_x, 83), Color(0.13, 0.17, 0.20), 3.0, false)
		draw_line(Vector2(crane_x, 30), Vector2(crane_x + 34, 20), Color(0.13, 0.17, 0.20), 2.0, false)
		draw_line(Vector2(crane_x + 34, 20), Vector2(crane_x + 16, 46), Color(0.13, 0.17, 0.20), 2.0, false)
	_draw_field_coil(Vector2(97, 68), Color(0.24, 0.67, 0.98), -1)
	_draw_field_coil(Vector2(145, 68), Color(0.96, 0.27, 0.24), 1)
	var sweep := fmod(visual_time * 28.0, 48.0)
	draw_line(Vector2(97 + sweep, 78), Vector2(97 + sweep, 124), Color(0.48, 0.87, 0.91, 0.16), 1.0, false)
	for scrap_index in 5:
		var x := 8.0 + scrap_index * 17.0
		draw_rect(Rect2(x, 132 - (scrap_index % 2) * 3, 11, 6), Color(0.17, 0.18, 0.20), true)
		draw_rect(Rect2(x + 2, 133 - (scrap_index % 2) * 3, 3, 2), Color(0.48, 0.28, 0.17), true)


func _draw_scrap_ascent() -> void:
	var left := 240.0
	draw_line(Vector2(left + 30, 20), Vector2(left + 30, 132), Color(0.17, 0.20, 0.23), 4.0, false)
	draw_line(Vector2(left + 30, 27), Vector2(left + 202, 27), Color(0.17, 0.20, 0.23), 4.0, false)
	for brace_x in range(286, 460, 28):
		draw_line(Vector2(brace_x, 25), Vector2(brace_x + 16, 48), Color(0.10, 0.13, 0.16), 2.0, false)
		draw_line(Vector2(brace_x + 16, 25), Vector2(brace_x, 48), Color(0.10, 0.13, 0.16), 2.0, false)
	for chain_x in [304.0, 366.0, 432.0]:
		for link_y in range(34, 126, 8):
			draw_rect(Rect2(chain_x, link_y, 2, 5), Color(0.24, 0.27, 0.28), false, 1.0)
	var pulse_y := 35.0 + fmod(visual_time * 22.0, 90.0)
	draw_rect(Rect2(364, pulse_y, 5, 2), Color(0.94, 0.65, 0.18, 0.62), true)


func _draw_behemoth_bay() -> void:
	var left := 480.0
	for rib_index in 5:
		var x := left + 18.0 + rib_index * 48.0
		draw_line(Vector2(x, 20), Vector2(x + 22, 86), Color(0.16, 0.18, 0.20), 5.0, false)
		draw_line(Vector2(x + 22, 86), Vector2(x + 7, 136), Color(0.12, 0.14, 0.16), 4.0, false)
	draw_rect(Rect2(552, 32, 88, 42), Color(0.028, 0.034, 0.044), true)
	draw_rect(Rect2(556, 36, 80, 34), Color(0.11, 0.13, 0.15), false, 2.0)
	for vent_index in 5:
		draw_rect(Rect2(562 + vent_index * 14, 43, 8, 20), Color(0.055, 0.061, 0.068), true)
	var warning_on := floori(visual_time * 6.0) % 8 < 5
	for lamp_x in [500.0, 548.0, 666.0, 706.0]:
		draw_rect(Rect2(lamp_x, 28, 5, 3), Color(0.96, 0.32, 0.18) if warning_on else Color(0.28, 0.12, 0.13), true)
	for stripe_index in 8:
		var stripe_color := Color(0.92, 0.57, 0.14) if stripe_index % 2 == 0 else Color(0.09, 0.10, 0.11)
		draw_rect(Rect2(568 + stripe_index * 8, 132, 8, 4), stripe_color, true)


func _draw_field_coil(center: Vector2, color: Color, sign_value: int) -> void:
	draw_circle(center, 13.0, Color(0.025, 0.032, 0.042))
	draw_arc(center, 10.0, 0.0, TAU, 16, Color(0.26, 0.31, 0.35), 3.0, false)
	draw_arc(center, 7.0, 0.0, TAU, 16, color, 2.0, false)
	draw_line(center + Vector2(-3, 0), center + Vector2(3, 0), Color.WHITE, 1.0, false)
	if sign_value > 0:
		draw_line(center + Vector2(0, -3), center + Vector2(0, 3), Color.WHITE, 1.0, false)


func _draw_hazards() -> void:
	for rect in hazards:
		draw_rect(rect, Color(0.07, 0.08, 0.09), true)
		for tooth_x in range(int(rect.position.x), int(rect.end.x), 8):
			var points := PackedVector2Array([
				Vector2(tooth_x, rect.position.y + 8),
				Vector2(tooth_x + 4, rect.position.y),
				Vector2(tooth_x + 8, rect.position.y + 8),
			])
			draw_colored_polygon(points, Color(0.65, 0.69, 0.67))


func capture_progress() -> Dictionary:
	var alive: Array[bool] = []
	for enemy in room_enemies:
		alive.append(is_instance_valid(enemy) and enemy.hp > 0)
	return {"entrance": entrance_switch_activated, "ascent": ascent_switch_activated, "polarity": polarity, "alive": alive, "boss_defeated": boss_defeated}


func restore_progress(data: Dictionary) -> void:
	entrance_switch_activated = bool(data.get("entrance", false))
	ascent_switch_activated = bool(data.get("ascent", false))
	_set_polarity(int(data.get("polarity", -1)), false)
	if entrance_switch_activated:
		entrance_anchor_settled = true
		doors[0].open_door()
	var alive: Array = data.get("alive", [])
	room_enemies_remaining = 0
	for index in room_enemies.size():
		if index < alive.size() and not bool(alive[index]):
			room_enemies[index].queue_free()
		else:
			room_enemies_remaining += 1
	_update_ascent_gate()
	boss_defeated = bool(data.get("boss_defeated", false))
	if boss_defeated:
		doors[2].open_door()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(settings_menu) and get_tree().current_scene == self and not get_tree().paused:
		_open_settings_menu()


func _room_visible(index: int) -> bool:
	var camera_x := camera.position.x if is_instance_valid(camera) else 120.0
	return absf((index + 0.5) * VIEW_SIZE.x - camera_x) <= VIEW_SIZE.x + 16
