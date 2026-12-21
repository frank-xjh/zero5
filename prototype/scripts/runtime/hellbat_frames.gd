extends RefCounted

const Frames := preload("res://scripts/runtime/factory_frames.gd")
const ROOT := "res://assets_local/rmz3_world/actors/dynamic/hellbat/hellbat/"
# Full OAM opaque bounds span x=[-55,57], y=[-94,2]; 120x104 @ pivot (58,96)
# prevents clipping wing tops on frames 19/20 and the right wingtip on frame 42.
const CANVAS := Vector2i(120, 104)
const PIVOT := Vector2i(58, 96)
static var _cached_frames: Array[Texture2D] = []
static var _cached_sequences: Array = []
var frames: Array[Texture2D] = []
var sequences: Array = []

static func sources() -> Array:
	var files := [ROOT+"metasprite.json", ROOT+"sequence.json"]
	for i in 19:
		files.append(ROOT+"sheet/%d.png"%i)
	return files

# Share decoded textures, but give each instance its own tracks and command dictionaries.
func read() -> bool:
	if not _cached_frames.is_empty() and not _cached_sequences.is_empty():
		frames = _cached_frames.duplicate()
		sequences = _cached_sequences.duplicate(true)
		return true
	var data = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"metasprite.json"))
	var tracks = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"sequence.json"))
	if not data is Dictionary or not tracks is Dictionary: return false
	var records: Variant = data.get("data", [])
	var seqs: Variant = tracks.get("data", [])
	if not records is Array or not seqs is Array: return false
	var sheets := []
	for i in 19:
		var sheet := Frames.read_keyed(ROOT+"sheet/%d.png"%i, Color.BLACK)
		if sheet == null:
			return false
		sheets.append(sheet)
	var built: Array[Texture2D] = []
	if not Frames.compose(records, sheets, CANVAS, PIVOT, built): return false
	if built.size() != 46 or seqs.size() != 21: return false
	built.make_read_only()
	seqs.make_read_only()
	_cached_frames = built
	_cached_sequences = seqs
	frames = _cached_frames.duplicate()
	sequences = _cached_sequences.duplicate(true)
	return true

func pose(track: int, tick: int) -> Texture2D:
	var last := 0
	for cmd in sequences[track]:
		if cmd.duration >= 254: break
		last = int(cmd.frameIdx)
		if tick < cmd.duration: break
		tick -= int(cmd.duration)
	return frames[last]
