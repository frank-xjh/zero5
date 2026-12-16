extends RefCounted

# Read only the supplied factory bank 0. No generated textures are exported.
const ROOT := "res://assets_local/rmz3_world/backgrounds/"
const BANK := ROOT + "tilesets/factory/factory0"
const STAGE := ROOT + "stages/repair_factory/"
const SOURCES := [BANK+".png", BANK+".pal", STAGE+"screen.bin", STAGE+"metatile.bin", STAGE+"metatile_attr.bin"]
# Room connections inferred from matching openings and ladder caps.
const ROOMS := {
	3: Vector2i(0,2), 4: Vector2i(1,2), 5: Vector2i(2,2),
	6: Vector2i(2,1), 7: Vector2i(1,1), 8: Vector2i(1,0), 9: Vector2i(2,0),
}
const CELL := Vector2i(15,10)
const SOLID := 1
const CAP_SIDE := 0x8001
const CAP := 0x800e
const RUNG := 0x800f
var grid := {}
var image: Image

static func available() -> bool:
	for path in SOURCES:
		if not FileAccess.file_exists(path):
			return false
	return true

func decode() -> bool:
	if not available():
		return false
	var screens := FileAccess.get_file_as_bytes(STAGE+"screen.bin")
	var tiles := FileAccess.get_file_as_bytes(STAGE+"metatile.bin")
	var attrs := FileAccess.get_file_as_bytes(STAGE+"metatile_attr.bin")
	var sheet := Image.new()
	if sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(BANK+".png")) != OK:
		return false
	var lines := FileAccess.get_file_as_string(BANK+".pal").strip_edges().split("\n")
	if sheet == null or sheet.get_size() != Vector2i(256,128) or lines.size() < 115 or screens.size() < 3000:
		return false
	var colors: Array[Color] = []
	for i in 112:
		var rgb := lines[i+3].strip_edges().split(" ",false)
		if rgb.size() != 3:
			return false
		colors.append(Color8(int(rgb[0]),int(rgb[1]),int(rgb[2])))
	# Tile zero is transparent. The grayscale PNG encodes indices in reverse.
	var inverse := sheet.get_pixel(0,0).r > 0.5
	image = Image.create(720,480,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	grid.clear()
	for room: int in ROOMS:
		for n in 150:
			var pos: Vector2i = ROOMS[room]*CELL + Vector2i(n%15,n/15)
			var id := screens.decode_u16((room*150+n)*2)
			if id*8+8 > tiles.size() or id*2+2 > attrs.size():
				return false
			var attr := attrs.decode_u16(id*2)
			if attr not in [0,SOLID,CAP_SIDE,CAP,RUNG]:
				return false
			grid[pos] = attr
			for q in 4:
				var entry := tiles.decode_u16(id*8+q*2)
				var index := entry & 1023
				var palette := (entry >> 12)-2
				if index >= 512 or palette < 0 or palette >= 7:
					return false
				var src := Vector2i(index%32,index/32)*8
				var dst := pos*16 + Vector2i(q%2,q/2)*8
				for y in 8:
					for x in 8:
						var u := 7-x if entry & 1024 else x
						var v := 7-y if entry & 2048 else y
						var pixel := roundi(sheet.get_pixel(src.x+u,src.y+v).r*15)
						if inverse: pixel = 15-pixel
						if pixel:
							image.set_pixel(dst.x+x,dst.y+y,colors[palette*16+pixel])
	return true

func build(stage: Node2D) -> void:
	# Merge horizontal runs to avoid seams under the player.
	for y in 30:
		var x := 0
		while x < 45:
			var attr: int = grid.get(Vector2i(x,y),0)
			if attr == CAP:
				var length := 1
				while grid.get(Vector2i(x,y+length)) == RUNG:
					length += 1
				var ladder := ClimbLadder.new()
				ladder.position = Vector2(x*16+8,y*16)
				ladder.height = length*16
				ladder.visible = false
				stage.add_child(ladder)
			if attr == SOLID:
				var first := x
				while grid.get(Vector2i(x,y)) == SOLID:
					x += 1
				solid(stage,Rect2(first*16,y*16,(x-first)*16,16))
				continue
			if attr == CAP or attr == CAP_SIDE:
				solid(stage,Rect2(x*16,y*16,16,4),true)
			x += 1

static func solid(stage: Node2D, rect: Rect2, one_way := false) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.one_way_collision = one_way
	if one_way: body.add_to_group("one_way_platform")
	body.add_child(col)
	stage.add_child(body)
