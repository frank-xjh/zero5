extends RefCounted

const ROOT := "res://assets_local/rmz3_world/actors/dynamic/hellbat/hellbat/"
const PIVOT := Vector2i(56,80)
var frames: Array[Texture2D] = []
var sequences: Array = []

static func sources() -> Array:
	var files := [ROOT+"metasprite.json", ROOT+"sequence.json"]
	for i in 19:
		files.append(ROOT+"sheet/%d.png"%i)
	return files

func read() -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"metasprite.json"))
	var tracks = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"sequence.json"))
	if not data is Dictionary or not tracks is Dictionary: return false
	sequences = tracks.data
	var sheets := []
	for i in 19:
		var sheet := Image.new()
		if sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(ROOT+"sheet/%d.png"%i)) != OK:
			return false
		sheet.convert(Image.FORMAT_RGBA8)
		for y in sheet.get_height():
			for x in sheet.get_width():
				var c := sheet.get_pixel(x,y)
				if c == Color.BLACK:
					sheet.set_pixel(x,y,Color.TRANSPARENT)
		sheets.append(sheet)
	if not preload("res://scripts/runtime/factory_frames.gd").compose(
			data.data, sheets, Vector2i(112,88), PIVOT, frames): return false
	return frames.size() == 46 and sequences.size() == 21

func pose(track: int, tick: int) -> Texture2D:
	var last := 0
	for cmd in sequences[track]:
		if cmd.duration >= 254: break
		last = int(cmd.frameIdx)
		if tick < cmd.duration: break
		tick -= int(cmd.duration)
	return frames[last]
