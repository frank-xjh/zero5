extends RefCounted

# Shared linear OBJ tile decoder for factory actors with different pivots.
static func read_keyed(path: String, key := Color.BLACK) -> Image:
	var sheet := Image.new()
	if sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	sheet.convert(Image.FORMAT_RGBA8)
	var key_rgba := key.to_rgba32()
	for y in sheet.get_height():
		for x in sheet.get_width():
			if sheet.get_pixel(x,y).to_rgba32() == key_rgba:
				sheet.set_pixel(x,y,Color.TRANSPARENT)
	return sheet

static func compose(records: Array, sheets: Array, canvas: Vector2i, pivot: Vector2i,
		frames: Array[Texture2D]) -> bool:
	for record in records:
		var img := Image.create(canvas.x,canvas.y,false,Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		if int(record.sheetIdx) < 0 or int(record.sheetIdx) >= sheets.size(): return false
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
				if tile < 0 or at.y >= src.get_height(): return false
				piece.blit_rect(src,Rect2i(at,Vector2i(8,8)),Vector2i(n*8%size.x,n*8/size.x*8))
			if part.xflip: piece.flip_x()
			if part.yflip: piece.flip_y()
			img.blend_rect(piece,Rect2i(Vector2i.ZERO,size),pivot+Vector2i(part.x,part.y))
		frames.append(ImageTexture.create_from_image(img))
	return true
