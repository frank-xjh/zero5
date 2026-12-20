extends RefCounted

const ROOT := "res://assets_local/rmz3_world/actors/static/door_2d/blue/"
const SOURCES := [ROOT+"metasprite.json", ROOT+"sequence.json", ROOT+"sheet.png"]
const PIVOT := Vector2i(21,80)
const SIZE := Vector2i(42,96)
const OPEN := 2
const CLOSE := 3
var frames: Array[Texture2D] = []
var tracks: Array[PackedByteArray] = []

func read() -> bool:
	var poses = JSON.parse_string(FileAccess.get_file_as_string(SOURCES[0]))
	var commands = JSON.parse_string(FileAccess.get_file_as_string(SOURCES[1]))
	if not poses is Dictionary or not commands is Dictionary: return false
	if poses.get("data", []).size() != 17 or commands.get("data", []).size() != 5: return false
	var sheet := Image.new()
	if sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCES[2])) != OK: return false
	sheet.convert(Image.FORMAT_RGBA8)
	# Palette entry zero is opaque green in this export.
	for y in sheet.get_height():
		for x in sheet.get_width():
			if sheet.get_pixel(x,y).to_rgba32() == 0x4aa473ff:
				sheet.set_pixel(x,y,Color.TRANSPARENT)
	# Track 4 uses frame 16 from a second sheet absent from this export.
	# All four operational tracks reference only sheet 0 (frames 0..15).
	frames.clear()
	tracks.clear()
	var records: Array = poses.data.slice(0,16)
	for record in records:
		# Mirror the housing only. Poses 5 and 7 already carry center bars
		# spanning both sides of the pivot. Drawing them twice erases detail.
		var parts := []
		for part in record.subsprites:
			parts.append(part)
			if int(part.tileNum) in [8,24]: continue
			var other: Dictionary = part.duplicate()
			other.x = -int(part.x)-int(part.size[0])
			other.xflip = not part.xflip
			parts.append(other)
		record.subsprites = parts
	if not preload("res://scripts/runtime/factory_frames.gd").compose(
			records, [sheet], SIZE, PIVOT, frames): return false
	for sequence in commands.data.slice(0,4):
		var track := PackedByteArray()
		if sequence.is_empty() or sequence.back().duration != 255: return false
		for cmd in sequence:
			if cmd.duration == 255: break
			if cmd.frameIdx < 0 or cmd.frameIdx >= frames.size() or cmd.duration < 1: return false
			for i in int(cmd.duration): track.append(int(cmd.frameIdx))
		if track.is_empty(): return false
		tracks.append(track)
	return true

func pose(track: int, tick: int) -> Texture2D:
	var timeline := tracks[track]
	return frames[timeline[clampi(tick,0,timeline.size()-1)]]
