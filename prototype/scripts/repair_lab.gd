extends Node2D

const Map := preload("res://scripts/runtime/factory_map.gd")
const UI := preload("res://scripts/ui_style.gd")
const Guard := preload("res://scripts/foundry_enemy.gd")
var map := Map.new()
var player: FeelPlayer
var clear := false
var guards: Array[PatrolEnemy] = []
var hud := Control.new()
var layer := 2
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.STAGE
	if not map.decode():
		push_error("Repair lab requires the restored factory bank and room data.")
		get_tree().change_scene_to_file.call_deferred("res://scenes/initial_menu.tscn")
		return
	var scenery := Sprite2D.new()
	scenery.texture = ImageTexture.create_from_image(map.image)
	scenery.centered = false
	add_child(scenery)
	map.build(self)
	Map.solid(self,Rect2(-16,0,16,480))
	Map.solid(self,Rect2(720,0,16,480))
	player = FeelPlayer.new()
	player.position = Vector2(32,433)
	add_child(player)
	player.fall_limit_y = 500
	player.add_child(preload("res://scripts/foundry_hurtbox.gd").new())
	player.suppress_menu_close_inputs_until_released()
	# Training placements only. The snapshot has no spawn table.
	for x in [160,384]:
		var guard := Guard.new()
		guard.player = player
		guard.position = Vector2(x,448-Guard.SIZE.y/2)
		guard.patrol_distance = 16
		add_child(guard)
		guards.append(guard)
	$Interface.add_child(hud)
	hud.draw.connect(_draw_hud)
	var view := preload("res://scripts/runtime/stage_view.gd").new()
	view.present.connect(_present)
	add_child(view)
	_present()
	camera.reset_smoothing()

func _physics_process(_delta: float) -> void:
	if not clear and player.position.x > 684 and player.position.y < 145 and player.is_on_floor():
		clear = true
		player.process_mode = PROCESS_MODE_DISABLED

func _present() -> void:
	# Only follow vertical motion in a ladder shaft, never on ordinary jumps.
	var pos := player.position
	if player.ladder != null or player.is_on_floor():
		layer = clampi(floori((pos.y+12)/160),0,2)
	var y := layer*160.0+80
	if player.ladder != null:
		var top: float = player.ladder.position.y
		y = clampf(pos.y,top-64,top+96)
	camera.position.x = roundf(clampf(pos.x,120 if layer == 2 else 360,600))
	camera.position.y = roundf(move_toward(camera.position.y,y,6)) if absf(camera.position.y-y)<200 else y
	hud.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0,0,720,480),Color("17243a"))
	for x in range(0,720,48):
		draw_rect(Rect2(x,0,44,480),Color("233448"))
		for y in range(0,480,32):
			draw_rect(Rect2(x+4,y,36,28),Color("1c2c40"))
			draw_rect(Rect2(x+6,y+2,12,2),Color("395565"))

func _draw_finish() -> void:
	var marker := Vector2(690,109) - (camera.position - Vector2(120,80))
	hud.draw_rect(Rect2(marker,Vector2(2,35)),UI.ACCENT)
	hud.draw_colored_polygon(PackedVector2Array([marker,marker+Vector2(15,5),marker+Vector2(0,10)]),Color("ffe385"))

func _draw_hud() -> void:
	if not clear and layer == 0 and camera.position.x > 570:
		_draw_finish()
	hud.draw_rect(Rect2(0,0,240,16),Color("091527ed"))
	var tip := "向左越过台阶" if layer == 1 else "向右前进"
	if layer > 0 and absf(player.position.x - (680 if layer == 2 else 280)) < 70:
		tip = "跳起按上抓梯"
	UI.text(hud,"修理工厂  %d/3" % (3-layer),Vector2(5,12),9,UI.ACCENT)
	UI.text(hud,tip,Vector2(90,12),9)
	UI.text(hud,"Esc 返回",Vector2(192,12),9,UI.MUTED)
	for i in FeelTuning.MAX_HP:
		hud.draw_rect(Rect2(4+i*4,14,3,2), UI.ACCENT if i < player.hp else UI.EDGE)
	if clear:
		UI.panel(hud,Rect2(40,54,160,48))
		UI.text(hud,"七屏训练完成",Vector2(82,74),12,UI.ACCENT)
		UI.text(hud,"R 重试    Enter 返回标题",Vector2(64,92),9)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or (clear and event.is_action_pressed("ui_accept")):
		get_tree().change_scene_to_file("res://scenes/initial_menu.tscn")
	elif clear and event.is_action_pressed("reset_lab"):
		get_tree().reload_current_scene()
