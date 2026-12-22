extends "res://scripts/repair_lab.gd"

# The factory stage with a stopwatch, for profile_factory_zones.gd. It only
# wraps the game's own calls, so entries and retries run the shipped code.
class TimedBank extends "res://scripts/runtime/factory_bank.gd":
	var read_us := 0

	func read() -> bool:
		var start := Time.get_ticks_usec()
		var ok := super()
		read_us += Time.get_ticks_usec() - start
		return ok

	func block_count() -> int:
		return _blocks.size()

class TimedMap extends "res://scripts/runtime/factory_map.gd":
	var decode_us := 0
	var build_us := 0

	func _init() -> void:
		data = TimedBank.new()

	func decode(zone := 0) -> bool:
		var start := Time.get_ticks_usec()
		var ok := super(zone)
		decode_us = Time.get_ticks_usec() - start
		return ok

	func build(stage: Node2D) -> void:
		var start := Time.get_ticks_usec()
		super(stage)
		build_us = Time.get_ticks_usec() - start

var entries: Array[Dictionary] = []

func _init() -> void:
	map = TimedMap.new()

func _enter(index: int, from_x := -1.0, keep_old := false) -> void:
	var blocks: int = map.data.block_count()
	var read: int = map.data.read_us
	var start := Time.get_ticks_usec()
	super(index, from_x, keep_old)
	var total := Time.get_ticks_usec() - start
	read = map.data.read_us - read
	entries.append({"zone": index + 1, "enter_ms": total / 1000.0, "read_ms": read / 1000.0,
		"decode_ms": (map.decode_us - read) / 1000.0, "build_ms": map.build_us / 1000.0,
		"new_blocks": map.data.block_count() - blocks})
