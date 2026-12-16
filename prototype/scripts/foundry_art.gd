extends Node2D

const SKY := preload("res://assets/foundry/sky.png")
const INK := Color("12152d")
const STEEL := Color("354364")
const RIM := Color("8ba8be")
const LIT := Color("91f8dd")
const GOLD := Color("ffb854")
static var horizon: Texture2D
var scroll := 0
var tick := 0
var floors: Array[Rect2] = []
var pits: Array[Rect2] = []

func _ready() -> void:
	if not horizon:
		var image := SKY.get_image()
		image.resize(360, 240, Image.INTERPOLATE_NEAREST)
		horizon = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _draw() -> void:
	draw_texture(horizon, Vector2(scroll - roundi(scroll/14.0), -28))
	# Bridge girders move more slowly than the playable track.
	for i in range(11):
		var x := i * 144 + roundi(scroll * 0.35) - 48
		if x > scroll + 260 or x < scroll - 160:
			continue
		draw_rect(Rect2(x,0,8,160), Color("262440"))
		draw_rect(Rect2(x+1,0,2,160), Color("524363"))
		for y in [32, 90, 136]:
			draw_rect(Rect2(x-2,y,12,4), INK)
			draw_rect(Rect2(x-1,y,8,1), STEEL)
		draw_line(Vector2(x+6,110),Vector2(x+60,160), Color("262440"), 4)
		draw_line(Vector2(x+6,38),Vector2(x+38,0), Color("262440"), 4)
	# Inner smelter bays have deep shadows with tall viewing windows.
	for room in [2,3,5,7]:
		var x: int = room * 240
		if x > scroll+240 or x+240 < scroll:
			continue
		draw_rect(Rect2(x,0,240,160), Color("15172da5"))
		for n in range(5):
			var col := x+48*n
			draw_rect(Rect2(col, 0, 48, 30), INK)
			draw_rect(Rect2(col, 28, 48, 3), STEEL)
			draw_rect(Rect2(col+4, 31, 5, 105), INK)
			draw_rect(Rect2(col+5, 32, 1, 99), STEEL)
			draw_rect(Rect2(col+14, 29, 21, 2), GOLD if room == 7 else LIT)
			draw_rect(Rect2(col, 101, 48, 39), Color("1e233e"))
			draw_rect(Rect2(col+2,102,44,2), STEEL)
			for v in 6:
				draw_rect(Rect2(col+7+v*6,111,3,18), INK)
				draw_rect(Rect2(col+7+v*6,122+(v+n)%4,2,5),Color("823846"))
	for pit in pits:
		if pit.end.x < scroll or pit.position.x > scroll+240:
			continue
		draw_rect(pit, Color("d3383e"))
		for x in range(int(pit.position.x), int(pit.end.x), 4):
			var y := pit.position.y - (1 if (x + tick/4) % 9 < 4 else 0)
			draw_rect(Rect2(x,y,4,2),Color("fff09e"))
			draw_rect(Rect2(x,y+2,4,3+(x%3)),Color("ff863c"))
	for r in floors:
		if r.end.x < scroll or r.position.x > scroll+240:
			continue
		_deck(r)
	for i in 18:
		var spark := Vector2(scroll+(47*i+tick/15)%240, 150-(i*29+tick/3)%108)
		draw_rect(Rect2(spark,Vector2(1,2)),Color("ffcc7580"))

func _deck(r: Rect2) -> void:
	var p := r.position
	draw_rect(r, INK)
	draw_rect(Rect2(p,Vector2(r.size.x,2)), LIT)
	draw_rect(Rect2(p+Vector2(0,2),Vector2(r.size.x,3)),STEEL)
	for x in range(int(p.x),int(r.end.x)-11,16):
		draw_rect(Rect2(x+1,p.y+2,10,1), RIM)
		draw_rect(Rect2(x+2,p.y+4,2,1), INK)
		if r.size.y >= 16:
			draw_rect(Rect2(x+1,p.y+7,14,10), STEEL)
			draw_rect(Rect2(x+2,p.y+8,12,8), Color("252943"))
			draw_rect(Rect2(x+3,p.y+8,2,2), RIM)
			draw_line(Vector2(x+6,p.y+15),Vector2(x+12,p.y+9), INK,2)
	for x in [p.x,r.end.x-7]:
		draw_rect(Rect2(x,p.y,7,3), GOLD)
