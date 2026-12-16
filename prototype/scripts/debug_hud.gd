class_name FeelDebugHud
extends Control

var telemetry: Dictionary = {}
var player_hp := FeelTuning.MAX_HP
var player_max_hp := FeelTuning.MAX_HP
var dummy_hp := TrainingDummy.MAX_HP
var dummy_max_hp := TrainingDummy.MAX_HP
var dummy_last_hit := "-"
var paused := false
var show_debug := false
var hit_banner_ticks := 0
var hit_banner := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	queue_redraw()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_debug"):
		show_debug = not show_debug
	if hit_banner_ticks > 0:
		hit_banner_ticks -= 1
	queue_redraw()


func update_telemetry(data: Dictionary) -> void:
	telemetry = data


func update_health(current: int, maximum: int) -> void:
	player_hp = current
	player_max_hp = maximum


func update_dummy(current: int, maximum: int, last_hit: String) -> void:
	dummy_hp = current
	dummy_max_hp = maximum
	dummy_last_hit = last_hit


func report_hit(label: String) -> void:
	hit_banner = label.to_upper()
	hit_banner_ticks = 24


func _draw() -> void:
	if not show_debug:
		return
	var font := ThemeDB.fallback_font
	var ink := Color(0.89, 0.94, 0.92)
	var muted := Color(0.43, 0.54, 0.58)
	draw_rect(Rect2(0, 0, 240, 16), Color(0.025, 0.031, 0.043, 0.92), true)
	_draw_meter(Rect2(4, 3, 48, 4), player_hp, player_max_hp, Color(0.20, 0.88, 0.59))
	_draw_meter(Rect2(188, 3, 48, 4), dummy_hp, dummy_max_hp, Color(0.97, 0.59, 0.13))
	draw_string(font, Vector2(4, 14), "ZERO %02d" % player_hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, ink)
	draw_string(font, Vector2(184, 14), "DUMMY %02d" % dummy_hp, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, ink)

	if not telemetry.is_empty():
		var position: Vector2 = telemetry.get("position", Vector2.ZERO)
		var speed: Vector2 = telemetry.get("velocity", Vector2.ZERO)
		var state_text := String(telemetry.get("state", "-")).to_upper()
		var line_one := "%s  V%+04d,%+04d  P%03d,%03d" % [state_text, roundi(speed.x), roundi(speed.y), roundi(position.x), roundi(position.y)]
		var line_two := "F%d W%d  C%02d B%02d D%02d T%02d  %s" % [int(telemetry.get("floor", false)), int(telemetry.get("wall", false)), int(telemetry.get("coyote", 0)), int(telemetry.get("buffer", 0)), int(telemetry.get("dash", 0)), int(telemetry.get("trail", 0)), String(telemetry.get("attack", "-"))]
		draw_rect(Rect2(18, 42, 184, 20), Color(0.025, 0.031, 0.043, 0.78), true)
		draw_string(font, Vector2(20, 50), line_one, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, ink)
		draw_string(font, Vector2(20, 59), line_two, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, muted)

	if hit_banner_ticks > 0:
		draw_string(font, Vector2(120, 72), hit_banner, HORIZONTAL_ALIGNMENT_CENTER, 76, 8, Color(0.98, 0.86, 0.34))
	if paused:
		draw_rect(Rect2(82, 69, 76, 22), Color(0.025, 0.031, 0.043, 0.94), true)
		draw_rect(Rect2(82, 69, 76, 22), Color(0.26, 0.88, 0.80), false, 1.0)
		draw_string(font, Vector2(82, 84), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 76, 9, ink)


func _draw_meter(rect: Rect2, value: int, maximum: int, color: Color) -> void:
	draw_rect(rect, Color(0.13, 0.16, 0.19), true)
	var ratio := clampf(float(value) / float(maxi(1, maximum)), 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), color, true)
