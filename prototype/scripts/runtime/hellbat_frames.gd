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
	for record in data.data:
		var img := Image.create(112,88,false,Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		var src: Image = sheets[int(record.sheetIdx)]
		var cols := src.get_width()/8
		# OBJ data is linear per part. Earlier OAM entries appear in front.
		for i in range(record.subsprites.size()-1,-1,-1):
			var part: Dictionary = record.subsprites[i]
			var size := Vector2i(part.size[0],part.size[1])
			var piece := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
			for n in (size.x*size.y/64):
				var tile := int(part.tileNum)+n
				var at := Vector2i(tile%cols,tile/cols)*8
				if at.y >= src.get_height(): return false
				piece.blit_rect(src,Rect2i(at,Vector2i(8,8)),Vector2i(n*8%size.x,n*8/size.x*8))
			if part.xflip: piece.flip_x()
			if part.yflip: piece.flip_y()
			img.blend_rect(piece,Rect2i(Vector2i.ZERO,size),PIVOT+Vector2i(part.x,part.y))
		frames.append(ImageTexture.create_from_image(img))
	return frames.size() == 46 and sequences.size() == 21

func pose(track: int, tick: int) -> Texture2D:
	var last := 0
	for cmd in sequences[track]:
		if cmd.duration >= 254: break
		last = int(cmd.frameIdx)
		if tick < cmd.duration: break
		tick -= int(cmd.duration)
	return frames[last]
