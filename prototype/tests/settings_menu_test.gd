extends SceneTree

const FERRIC_SCENE := preload("res://scenes/ferric_slice.tscn")
const TEST_CONFIG_PATH := "user://rockman_zero5_settings_menu_test.cfg"

var failures := 0
var stage: Node2D
var settings: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_release_actions()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CONFIG_PATH))
	settings = root.get_node("SettingsService")
	settings.config_path = TEST_CONFIG_PATH
	settings.reset_defaults()
	settings.save()

	stage = FERRIC_SCENE.instantiate()
	root.add_child(stage)
	await process_frame
	await _wait_physics(2)

	await _test_pause_and_equipment()
	await _test_menu_close_input_suppression()
	await _test_equipped_weapon_routes()
	await _test_quick_loadout_switch()
	await _test_binding_capture()
	await _test_hitstop_close_contract()

	_release_actions()
	paused = false
	stage.queue_free()
	await process_frame
	settings.reset_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CONFIG_PATH))

	if failures == 0:
		print("SETTINGS_MENU_TEST: PASS")
		quit(0)
	else:
		push_error("SETTINGS_MENU_TEST: %d failure(s)" % failures)
		quit(1)


func _test_pause_and_equipment() -> void:
	var menu: SettingsMenu = stage.settings_menu
	var player: FeelPlayer = stage.player
	_check(menu != null and not menu.is_menu_open(), "settings menu is attached to the stage and starts closed")
	_check(menu.process_mode == Node.PROCESS_MODE_ALWAYS and menu.size == Vector2(240, 160), "settings menu remains active while covering the 240x160 viewport")

	stage._unhandled_input(_key_event(KEY_ESCAPE))
	_check(stage.manual_paused and paused and menu.is_menu_open() and menu.visible, "Pause opens the full settings menu and freezes the stage")
	await _wait_menu_transition(menu)
	var frozen_position := player.global_position
	var frozen_velocity := player.velocity
	Input.action_press(&"move_right")
	await _wait_physics(3)
	Input.action_release(&"move_right")
	_check(player.global_position.is_equal_approx(frozen_position) and player.velocity.is_equal_approx(frozen_velocity), "player movement remains frozen while the settings menu processes input")

	menu.set_page(0)
	menu.select_row(0)
	menu._input(_action_event(&"ui_accept"))
	_check(menu.weapon_selector_open(), "confirming MAIN opens the original-style weapon selector")
	menu._input(_action_event(&"move_right"))
	menu._input(_action_event(&"ui_accept"))
	_check(settings.get_loadout_weapon("A", "main") == "buster" and settings.get_loadout_weapon("A", "sub") == "saber", "confirming MAIN performs the original-style occupied-slot weapon swap")
	_check(player.action_for_weapon("buster") == &"main_attack" and player.action_for_weapon("saber") == &"sub_attack", "Player routes weapons through the newly swapped main and sub buttons")
	_check(player.slot_for_weapon("buster") == "main" and player.slot_for_weapon("saber") == "sub", "charge indicators follow the equipped weapon slots")

	menu._input(_action_event(&"ui_cancel"))
	await _wait_menu_transition(menu)
	_check(not menu.is_menu_open() and not stage.manual_paused and not paused, "the sub/cancel button closes an ordinary pause without leaving the tree frozen")


func _test_menu_close_input_suppression() -> void:
	var menu: SettingsMenu = stage.settings_menu
	var player: FeelPlayer = stage.player
	player.cancel_weapon_state_for_equipment_change()
	_clear_buster_shots()

	stage._open_settings_menu()
	await _wait_menu_transition(menu)
	menu._input(_action_event(&"ui_cancel"))
	await _wait_menu_transition(menu)
	await _wait_physics(2)
	var weapon_did_not_leak := player.attack_data.is_empty() and get_nodes_in_group("player_buster").is_empty()
	_check(weapon_did_not_leak and player.attack_data.is_empty(), "dedicated menu Cancel cannot leak into a weapon action on resume")

	stage._open_settings_menu()
	await _wait_menu_transition(menu)
	Input.action_press(&"dash")
	menu._input(_action_event(&"dash"))
	await _wait_physics(2)
	var dash_did_not_leak := player.dash_ticks == 0 and menu.is_menu_open()
	Input.action_release(&"dash")
	await _wait_physics(2)
	_check(dash_did_not_leak and player.dash_ticks == 0, "Dash neither closes the menu nor starts gameplay while paused")
	menu._input(_action_event(&"ui_cancel"))
	await _wait_menu_transition(menu)

	stage._open_settings_menu()
	await _wait_menu_transition(menu)
	var main_before := String(settings.get_loadout_weapon(settings.get_active_loadout(), "main"))
	menu.select_row(0)
	menu._input(_key_event(KEY_ENTER))
	_check(menu.is_menu_open() and menu.weapon_selector_open() and settings.get_loadout_weapon(settings.get_active_loadout(), "main") == main_before, "Enter confirms the current row without doubling as Pause")
	menu._input(_action_event(&"ui_cancel"))
	menu._input(_key_event(KEY_ESCAPE))
	await _wait_menu_transition(menu)


func _test_equipped_weapon_routes() -> void:
	var player: FeelPlayer = stage.player
	_clear_buster_shots()
	player.cancel_weapon_state_for_equipment_change()
	player.global_position = Vector2(170, 125)
	player.velocity = Vector2.ZERO
	await _wait_physics(2)
	player.buster_cooldown_ticks = 0
	Input.action_press(&"main_attack")
	await _wait_physics(2)
	Input.action_release(&"main_attack")
	await physics_frame
	var routed_shots := get_nodes_in_group("player_buster")
	_check(not routed_shots.is_empty(), "main-slot input fires Buster after Buster is equipped as main (route=%s paused=%s cooldown=%d pending=%s)" % [player.action_for_weapon("buster"), paused, player.buster_cooldown_ticks, player.buster_pending])

	_clear_buster_shots()
	await process_frame
	player.cancel_weapon_state_for_equipment_change()
	Input.action_press(&"sub_attack")
	await _wait_physics(2)
	Input.action_release(&"sub_attack")
	_check(not player.attack_data.is_empty() and String(player.attack_data.get("label", "")).begins_with("saber"), "sub-slot input starts Saber after Saber is equipped as sub")
	player.cancel_weapon_state_for_equipment_change()
	await physics_frame


func _test_quick_loadout_switch() -> void:
	var player: FeelPlayer = stage.player
	settings.set_active_loadout("A")
	player.loadout_switch_cooldown_ticks = 0
	Input.action_press(&"switch_loadout")
	await _wait_physics(2)
	Input.action_release(&"switch_loadout")
	_check(settings.get_active_loadout() == "B" and player.loadout_switch_cooldown_ticks > 0, "Q/Select changes the complete A/B loadout with a six-Tick repeat lock (active=%s cooldown=%d paused=%s death=%d)" % [settings.get_active_loadout(), player.loadout_switch_cooldown_ticks, paused, player.death_ticks])


func _test_binding_capture() -> void:
	var menu: SettingsMenu = stage.settings_menu
	stage._open_settings_menu()
	await _wait_menu_transition(menu)
	menu.set_page(2)
	await _wait_menu_transition(menu)
	menu.select_row(4)
	menu._input(_action_event(&"ui_accept"))
	_check(menu.is_capturing_binding() and menu.captured_action_name() == &"jump", "confirming a control row enters keyboard capture")
	menu._input(_key_event(KEY_T))
	_check(not menu.is_capturing_binding() and settings.get_keyboard_bindings(&"jump") == [KEY_T], "captured key replaces the keyboard binding")
	stage._configure_input_map()
	_check(_keyboard_keys(&"jump") == [KEY_T], "re-entering the stage input setup does not restore old default keys")

	menu.select_row(4)
	menu._input(_action_event(&"ui_accept"))
	menu._input(_key_event(KEY_ESCAPE))
	_check(not menu.is_capturing_binding() and settings.get_keyboard_bindings(&"jump") == [KEY_T], "Escape cancels capture without changing the current binding")
	menu._input(_action_event(&"ui_cancel"))
	await _wait_menu_transition(menu)


func _test_hitstop_close_contract() -> void:
	var menu: SettingsMenu = stage.settings_menu
	stage._open_settings_menu()
	await _wait_menu_transition(menu)
	stage.hitstop_ticks = 20
	menu._input(_action_event(&"ui_cancel"))
	await _wait_menu_transition(menu)
	_check(not stage.manual_paused and paused and stage.hitstop_ticks > 0, "closing settings during Hitstop keeps the SceneTree paused")
	while stage.hitstop_ticks > 0:
		await physics_frame
	_check(stage.hitstop_ticks == 0 and not paused, "the always-processing stage releases pause only after Hitstop finishes")


func _action_event(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _key_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _keyboard_keys(action: StringName) -> Array[int]:
	var keys: Array[int] = []
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			keys.append(int(event.physical_keycode))
	return keys


func _clear_buster_shots() -> void:
	for shot: Node in get_nodes_in_group("player_buster"):
		shot.queue_free()


func _release_actions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"main_attack", &"sub_attack", &"dash", &"pause", &"switch_loadout"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _wait_menu_transition(menu: SettingsMenu, maximum_frames: int = 30) -> void:
	var frames := 0
	while menu.is_transitioning() and frames < maximum_frames:
		await physics_frame
		frames += 1
	_check(not menu.is_transitioning(), "menu transition finishes within %d process frames" % maximum_frames)


func _wait_physics(ticks: int) -> void:
	for _tick in ticks:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
