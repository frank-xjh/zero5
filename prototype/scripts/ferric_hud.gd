class_name FerricHud
extends "res://scripts/runtime/health_gauges.gd"

var room_index := 0
var polarity := -1
var paused := false
var checkpoint_flash_ticks := 0
var banner_ticks := 0
var banner_text := ""
var telemetry: Dictionary = {}
var show_debug := false
var debug_input_enabled := true


func _ready() -> void:
	super()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if debug_input_enabled and Input.is_action_just_pressed("toggle_debug"):
		show_debug = not show_debug
	checkpoint_flash_ticks = maxi(0, checkpoint_flash_ticks - 1)
	banner_ticks = maxi(0, banner_ticks - 1)
	queue_redraw()


func update_room(index: int) -> void:
	room_index = clampi(index, 0, 2)


func update_polarity(value: int) -> void:
	polarity = 1 if value >= 0 else -1


func update_telemetry(data: Dictionary) -> void:
	telemetry = data
	main_weapon = String(data.get("main_weapon", "saber"))
	sub_weapon = String(data.get("sub_weapon", "buster"))


func report_checkpoint() -> void:
	checkpoint_flash_ticks = 48
	show_banner("CHECKPOINT", 48)


func show_banner(text: String, ticks: int = 54) -> void:
	banner_text = text
	banner_ticks = ticks


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color(0.91, 0.95, 0.91)
	var muted := Color(0.47, 0.58, 0.60)
	super()

	var loadout := String(telemetry.get("loadout", "A"))
	draw_rect(Rect2(102, 2, 51, 12), Color(0.020, 0.027, 0.038, 0.78), true)
	draw_string(font, Vector2(105, 11), loadout, HORIZONTAL_ALIGNMENT_LEFT, 8, 7, ink)
	_draw_polarity_core(Vector2(122, 8))
	draw_string(font, Vector2(132, 11), "R%d" % (room_index + 1), HORIZONTAL_ALIGNMENT_LEFT, 16, 7, ink)

	if checkpoint_flash_ticks > 0:
		var bright := checkpoint_flash_ticks % 8 < 5
		var color := Color(0.34, 1.0, 0.72, 0.90 if bright else 0.35)
		draw_rect(Rect2(96, 6, 4, 4), color, true)

	if banner_ticks > 0:
		var width := 104.0
		draw_rect(Rect2(68, 25, width, 15), Color(0.020, 0.027, 0.038, 0.88), true)
		draw_rect(Rect2(68, 25, width, 15), Color(0.23, 0.79, 0.68), false, 1.0)
		draw_string(font, Vector2(68, 35), banner_text, HORIZONTAL_ALIGNMENT_CENTER, width, 8, ink)

	if show_debug and not telemetry.is_empty():
		var position: Vector2 = telemetry.get("position", Vector2.ZERO)
		var speed: Vector2 = telemetry.get("velocity", Vector2.ZERO)
		var state_text := String(telemetry.get("state", "-")).to_upper()
		var debug_text := "%s  V%+04d,%+04d  P%03d,%03d" % [state_text, roundi(speed.x), roundi(speed.y), roundi(position.x), roundi(position.y)]
		draw_rect(Rect2(3, 145, 176, 12), Color(0.020, 0.027, 0.038, 0.84), true)
		draw_string(font, Vector2(5, 154), debug_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, muted)

	if paused:
		draw_rect(Rect2(82, 69, 76, 22), Color(0.020, 0.027, 0.038, 0.96), true)
		draw_rect(Rect2(82, 69, 76, 22), Color(0.26, 0.88, 0.74), false, 1.0)
		draw_string(font, Vector2(82, 84), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 76, 9, ink)


func _draw_polarity_core(center: Vector2) -> void:
	var field := Color(0.94, 0.25, 0.25) if polarity > 0 else Color(0.22, 0.67, 0.98)
	draw_circle(center, 6.0, Color(0.025, 0.034, 0.046))
	draw_circle(center, 4.0, field)
	draw_line(center + Vector2(-2, 0), center + Vector2(2, 0), Color.WHITE, 1.0, false)
	if polarity > 0:
		draw_line(center + Vector2(0, -2), center + Vector2(0, 2), Color.WHITE, 1.0, false)
