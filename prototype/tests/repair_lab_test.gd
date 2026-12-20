extends SceneTree
# Bare numbers walk to X, j jumps to X, f fires while walking.
# u climbs, d descends, v drops through, w waits, s fires for N ticks.
const ROUTE := [
"f680 u112 638 j558 398 j318 280 u112 318 j402 558 j642 690",
"130 w15 j208 230 j304 j382 398 j472 648 u122 526 j540 j606 688",
"205 j280 330 j348 j420 f608 j636 j694",
"96 j176 j256 288 j368 j448 480 j560 j640 f940 1128 d110 1177",
"217","f217","217",
"200 u130 152 u200 88 u120 212",
"130 j210 340 j420 545 j625 648 j712 828 j888 f1035 j1090 1160",
"w20 v42 v42 v42 v42 42",
"128 j208 j272 j336 j416 f680 d110 520 d115 688",
"46 j112 j200 u100",
"190 w12 f217",
"217","f130 s660"
]
func _init():
	run.call_deferred()
func run():
	root.get_node("SessionService").save_path = "user://repair_test.json"
	change_scene_to_file("res://scenes/initial_menu.tscn")
	for i in 4: await physics_frame
	current_scene.selected_index = 6
	current_scene._activate_selection()
	for i in 6: await physics_frame
	if not current_scene.player.using_original_zero_sprites or current_scene.map.grid.size() != 1050 or get_nodes_in_group("ladder").size() != 2:
		push_error("Factory entry or private sprite mismatch")
		quit(1)
		return
	var audit := preload("res://tests/factory_jump_audit.gd").new()
	physics_frame.connect(audit.observe.bind(self))
	for z in ROUTE.size():
		var p = current_scene.player
		var fire = p.action_for_weapon("buster")
		var report = str(z)+" "+str(p.position)
		for step in ROUTE[z].split(" "):
			audit.step = step
			var key = step[0]
			var n = step.to_int()
			var moving = key not in ["d","s","w","u","v"]
			var dir = signf(n-p.position.x)
			var action = "move_right" if dir>0 else "move_left"
			if key in ["j","u","v"]: Input.action_press("jump")
			if key=="u":Input.action_press("move_up")
			if key in ["d","v"]:Input.action_press("move_down")
			if moving: Input.action_press(action)
			for i in (360 if moving else n):
				if not is_instance_valid(p) or (moving and (n-p.position.x)*dir<=1):break
				if key in ["s","f"] and i%11==0:Input.action_press(fire)
				else:Input.action_release(fire)
				await physics_frame
			for a in [action,"jump","move_up","move_down",fire]:Input.action_release(a)
			for i in (30 if key=="j" else 4):await physics_frame
			if not is_instance_valid(p):break
			if z == 0 and step == "f680" and p.hp != FeelTuning.MAX_HP:
				push_error("First two patrols should be clearable without damage")
				quit(1)
				return
			report+=" "+step+"="+str(p.position.round())
			if moving and absf(n-p.position.x)>34:break
		# A door crossing pauses the room: open, scroll, close.
		for i in 260:
			if not current_scene.player.door_2d: break
			await physics_frame
		for i in 14: await physics_frame
		print(report)
		if (z < 14 and current_scene.zone != z+1) or (z == 14 and (not current_scene.clear or not get_nodes_in_group("scrap_projectile").is_empty() or not get_nodes_in_group("player_buster").is_empty())) or current_scene.retries:
			push_error("Route failed at zone %s" % z)
			quit(1)
			return
	physics_frame.disconnect(audit.observe)
	if not audit.finish(ROUTE):
		quit(1)
		return
	print("REPAIR LAB 15 zones cleared")
	# Separate checkpoint case after the uninterrupted run.
	reload_current_scene()
	for i in 6: await physics_frame
	current_scene._enter(3)
	for i in 5: await physics_frame
	Input.action_press("move_right")
	for i in 65: await physics_frame
	Input.action_release("move_right")
	for i in 65: await physics_frame
	if current_scene.retries != 1 or current_scene.zone != 3 or absf(current_scene.player.position.x-32) > 1 or current_scene.player.hp != FeelTuning.MAX_HP:
		push_error("Pit did not restore the current section")
		quit(1)
		return
	print("REPAIR LAB checkpoint restored")
	quit()
