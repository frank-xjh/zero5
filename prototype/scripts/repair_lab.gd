extends Node2D

const Map := preload("res://scripts/runtime/factory_map.gd")
const UI := preload("res://scripts/ui_style.gd")
const Hellbat := preload("res://scripts/factory_hellbat.gd")
const PADS := {
	1:[[304,256,48],[526,112,52]],
	2:[[334,192,60]],
	3:[[176,96,48],[368,96,48],[560,96,48]],
	8:[[712,128,112],[820,128,32],[1028,128,32]],
	9:[[130,592,144]],
	10:[[208,112,48],[272,112,48],[336,112,48],[560,432,128]],
	11:[[112,112,48],[200,112,48]],
	12:[[48,304,64]]
}
const PATROLS := {
	0:[Vector2(160,448),Vector2(384,448)],
	2:[Vector2(560,160)],3:[Vector2(830,96)],
	5:[Vector2(184,144)],8:[Vector2(950,128)],
	10:[Vector2(548,112)],12:[Vector2(174,304)]
}
var map := Map.new()
var player: FeelPlayer
var boss: Hellbat
var world: Node2D
var machinery: Node2D
var clear := false
var hud := Control.new()
var layer := 2
var zone := 0
var elapsed := 0
var retries := 0
var gate_ticks := 0
var music := AudioStreamPlayer.new()

@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.STAGE
	music.bus = &"Music"
	music.volume_db = -8
	add_child(music)
	$Interface.add_child(hud)
	hud.draw.connect(_draw_hud)
	var view := preload("res://scripts/runtime/stage_view.gd").new()
	view.present.connect(_present)
	add_child(view)
	_enter(0)

func _enter(index: int) -> void:
	zone = index
	layer = 2
	gate_ticks = 0
	if world: world.free()
	world = Node2D.new()
	add_child(world)
	if not map.decode(zone):
		_invalid_data()
		return
	var scenery := Sprite2D.new()
	scenery.texture = ImageTexture.create_from_image(map.image)
	scenery.centered = false
	world.add_child(scenery)
	map.build(world)
	machinery = Node2D.new()
	machinery.draw.connect(_draw_machinery)
	world.add_child(machinery)
	for spec in PADS.get(zone,[]):
		var pad := OneWayPlatform.new()
		pad.position = Vector2(spec[0],spec[1]+3)
		pad.platform_size.x = spec[2]
		world.add_child(pad)
	if zone == 7:
		var ladder := ClimbLadder.new()
		ladder.position = Vector2(152,256)
		ladder.height = 304
		world.add_child(ladder)
	player = FeelPlayer.new()
	player.position = Map.ZONES[zone][2]-Vector2(0,15)
	world.add_child(player)
	player.fall_limit_y = map.size.y+20
	player.add_child(preload("res://scripts/foundry_hurtbox.gd").new())
	player.suppress_menu_close_inputs_until_released()
	player.respawned.connect(_retry)
	for feet in PATROLS.get(zone,[]):
		var guard := preload("res://scripts/factory_guard.gd").new()
		guard.position = feet
		guard.patrol_distance = 12
		world.add_child(guard)
		guard.set_player_target(player)
		guard.cooldown_ticks = 75
	if zone == 14:
		boss = Hellbat.new()
		if not boss.art.read():
			boss.free()
			_invalid_data()
			return
		boss.player = player
		boss.position = Vector2(boss.start_x,141)
		world.add_child(boss)
	if zone == 14 or not music.playing:
		music.stream = preload("res://assets/foundry/overload.ogg") if boss else preload("res://assets/foundry/shift.ogg")
		music.stream.loop = true
		if DisplayServer.get_name() != "headless": music.play()
	camera.limit_right = 336 if boss else map.size.x
	camera.limit_bottom = map.size.y
	camera.position = player.position
	_present()
	queue_redraw()

func _invalid_data() -> void:
	push_error("Repair Factory data incomplete")
	process_mode = PROCESS_MODE_DISABLED
	get_tree().change_scene_to_file.call_deferred("res://scenes/initial_menu.tscn")

func _retry() -> void:
	retries += 1
	_enter.call_deferred(zone)

func _locked() -> bool:
	return zone == 5 and get_tree().get_first_node_in_group("enemy") != null

func _physics_process(_delta: float) -> void:
	if clear: return
	elapsed += 1
	if elapsed % 3 == 0 and (map.belts or zone == 12): machinery.queue_redraw()
	if player.death_ticks: return
	var feet := player.position+Vector2(0,15)
	for rect in map.hazards:
		if rect.has_point(feet):
			player.kill()
			return
	if boss:
		if boss.hp == 0:
			clear = true
			world.process_mode = PROCESS_MODE_DISABLED
			music.stop()
			hud.queue_redraw()
		return
	if zone == 12 and feet.x > 184 and feet.y <= 161 and player.is_on_floor():
		player.position = Vector2(40,289)
		player.velocity = Vector2.ZERO
		return
	var goal: Vector2 = Map.ZONES[zone][3]
	var reached := absf(feet.x-goal.x)<16 and absf(feet.y-goal.y)<6 and player.is_on_floor()
	if zone == 11: reached = player.ladder != null and feet.y < 52
	if reached and not _locked(): gate_ticks += 1
	else: gate_ticks = 0
	if gate_ticks == 8: _enter.call_deferred(zone+1)

func _present() -> void:
	if not player: return
	var pos := player.position
	if zone == 0:
		if player.ladder != null or player.is_on_floor():
			layer = clampi(floori((pos.y+12)/160),0,2)
		var y := layer*160.0+80
		if player.ladder != null:
			var top: float = player.ladder.position.y
			y = clampf(pos.y,top-64,top+96)
		pos.y = move_toward(camera.position.y,y,6) if absf(camera.position.y-y)<200 else y
		if layer != 2: pos.x = maxf(pos.x,360)
	camera.position = Vector2(clampf(pos.x,120,camera.limit_right-120),clampf(pos.y,80,map.size.y-80)).round()
	hud.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,map.size),Color("17243a"))
	for x in range(0,map.size.x,48):
		draw_rect(Rect2(x,0,44,map.size.y),Color("233448"))
		for y in range(0,map.size.y,32):
			draw_rect(Rect2(x+4,y,36,28),Color("1c2c40"))
			draw_rect(Rect2(x+6,y+2,12,2),Color("395565"))

func _draw_machinery() -> void:
	for rect in map.belts:
		var direction := 1 if map.grid[Vector2i(rect.position/16)] == Map.EAST else -1
		var offset := (elapsed/3*direction) & 15
		for i in int(rect.size.x/16):
			var point: Vector2 = rect.position + Vector2(i*16+offset,6)
			machinery.draw_line(point-Vector2(2*direction,2),point,UI.ACCENT)
			machinery.draw_line(point-Vector2(2*direction,-2),point,UI.ACCENT)
	if zone == 12:
		machinery.draw_rect(Rect2(184,157,40,3),UI.ACCENT)
		for i in 3:
			var point := Vector2(202,126+i*8+(elapsed/4)%8)
			machinery.draw_line(point-Vector2(5,4),point,UI.ACCENT,2)
			machinery.draw_line(point+Vector2(5,-4),point,UI.ACCENT,2)

func _tip() -> String:
	match zone:
		0:
			if layer > 0 and absf(player.position.x - (680 if layer == 2 else 280)) < 70: return "跳起按上抓梯"
			if layer == 1: return "向左越过台阶"
		1:
			if player.position.y < 145: return "从左侧跳上平台"
			if player.position.x > 570: return "跳起按上抓梯"
		3,10: return "梯口按下"
		5: if _locked(): return "击破守卫解锁"
		7,11: return "跳起按上抓梯"
		8: return "跳过尖刺"
		9: return "下＋跳 穿过传送带"
		12: if player.position.y < 160: return "右侧传送至下层"
		14: return "地狱蝙蝠"
	return "向右前进"

func _draw_hud() -> void:
	if not player: return
	var origin := camera.position-Vector2(120,80)
	if not boss:
		var marker: Vector2 = Map.ZONES[zone][3]-origin-Vector2(0,35)
		if zone == 11: marker.y = 20
		var color := Color("ff8050") if _locked() else UI.ACCENT
		hud.draw_rect(Rect2(marker,Vector2(2,35)),color)
		hud.draw_colored_polygon(PackedVector2Array([marker,marker+Vector2(13,5),marker+Vector2(0,10)]),color)
	hud.draw_rect(Rect2(0,0,240,16),Color("091527ed"))
	UI.text(hud,"%02d/15 %s" % [zone+1,Map.ZONES[zone][0]],Vector2(5,12),9,UI.ACCENT)
	UI.text(hud,_tip(),Vector2(100,12),9)
	UI.text(hud,"Esc 返回",Vector2(192,12),9,UI.MUTED)
	for i in FeelTuning.MAX_HP:
		hud.draw_rect(Rect2(4+i*4,14,3,2), UI.ACCENT if i < player.hp else UI.EDGE)
	if boss:
		hud.draw_rect(Rect2(100,14,boss.hp*2,2),Color("ff795f"))
	if clear:
		UI.panel(hud,Rect2(34,46,172,68))
		UI.text(hud,"修理工厂通关",Vector2(83,65),12,UI.ACCENT)
		UI.text(hud,"用时 %02d:%02d    重试 %d" % [elapsed/3600,elapsed/60%60,retries],Vector2(64,83),9)
		UI.text(hud,"R 重试    Enter 返回标题",Vector2(64,101),9)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or (clear and event.is_action_pressed("ui_accept")):
		get_tree().change_scene_to_file("res://scenes/initial_menu.tscn")
	elif clear and event.is_action_pressed("reset_lab"):
		get_tree().reload_current_scene()

func _exit_tree() -> void:
	music.stop()
