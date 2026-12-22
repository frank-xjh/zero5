extends "res://tests/repair_lab_test.gd"
# Plays the whole factory route on the unmodified stage and lists every drawn
# frame over LONG_MS as zone@tick=milliseconds. Needs a window. Set
# MESA_SHADER_CACHE_DISABLE=true to see first draws that compile a shader.

const LONG_MS := 28.0
var last := 0
var long: Array[String] = []

func _init() -> void:
	super()
	RenderingServer.frame_post_draw.connect(_drawn)

func _drawn() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now-last)/1000.0
	last = now
	var stage := current_scene
	if stage == null or not "zone" in stage: return
	if ms > LONG_MS: long.append("%02d@%d=%.0f" % [stage.zone+1,stage.elapsed,ms])

func _finalize() -> void:
	print("LONG FRAMES over %d ms: %s" % [LONG_MS," ".join(long)])
