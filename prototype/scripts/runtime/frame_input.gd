class_name FrameSnapshot
extends Node

# Lower physics priorities run first. Menus keep using native UI events.
enum Phase { INPUT = -600, STAGE = -500, PLATFORM = -400, ENEMY = -300,
	PLAYER = -200, PROJECTILE = -100, CONTACT = 100, VIEW = 200 }

const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down", &"jump",
	&"dash", &"main_attack", &"sub_attack", &"switch_loadout", &"reset_lab",
]
var _strength := {}
var _pressed := {}
var _released := {}
var _held := {}
var frame := -1
var direction_edge := 0
var _last_direction_edge := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # Include hitstop, without advancing player timers.
	process_physics_priority = Phase.INPUT
	get_window().window_input.connect(_record_direction_press)

func _record_direction_press(event: InputEvent) -> void:
	var left_pressed := event.is_action_pressed("move_left")
	var right_pressed := event.is_action_pressed("move_right")
	if left_pressed == right_pressed:
		return
	_last_direction_edge = -1 if left_pressed else 1


func _physics_process(_delta: float) -> void:
	direction_edge = _last_direction_edge
	_last_direction_edge = 0
	frame = Engine.get_physics_frames()
	for action in ACTIONS:
		_strength[action] = Input.get_action_strength(action)
		_pressed[action] = Input.is_action_just_pressed(action)
		_released[action] = Input.is_action_just_released(action)
		_held[action] = Input.is_action_pressed(action)

func strength(action: StringName) -> float:
	return _strength[action]

func pressed(action: StringName) -> bool:
	return _pressed[action]

func released(action: StringName) -> bool:
	return _released[action]

func held(action: StringName) -> bool:
	return _held[action]
