extends SceneTree
# Run against --main-pack from an empty directory. Only the external test script
# comes from the checkout. All res:// lookups below go through the finished PCK.
const FACTORY := "res://scenes/repair_lab.tscn"
const PUBLIC_STAGE := "res://scenes/foundry.tscn"
const IMPORTS := "res://.godot/imported/"

func _init() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	push_error("PACK CHECK " + reason)
	quit(1)

# Walk hidden directories as well. A private texture can survive under
# .godot/imported/ even if its assets_local/ source directory is absent.
func _portable_error(manifest: String) -> String:
	# The launcher prepares this outside the pack. A renamed file still matches.
	var hashes := FileAccess.open(manifest, FileAccess.READ)
	if hashes == null:
		return "private asset manifest unavailable"
	var private_hashes := {}
	for digest in hashes.get_as_text().split("\n", false):
		private_hashes[digest] = true
	hashes.close()
	var allowed_imports := {}
	var imported: Array[String] = []
	var pending := ["res://"]
	while not pending.is_empty():
		var path: String = pending.pop_back()
		var dir := DirAccess.open(path)
		if dir == null:
			return "cannot inspect " + path
		dir.include_hidden = true
		for name in dir.get_directories():
			var sub := path.path_join(name)
			if name.to_lower() in ["assets_local", "private_snapshot"]:
				return "private directory " + sub
			pending.append(sub)
		for name in dir.get_files():
			var file := path.path_join(name)
			var digest := FileAccess.get_sha256(file)
			if digest.is_empty():
				return "cannot read " + file
			if private_hashes.has(digest):
				return "private asset content " + file
			if file.begins_with(IMPORTS):
				imported.append(file)
			elif file.ends_with(".import"):
				var meta := ConfigFile.new()
				if not file.begins_with("res://assets/") or meta.load(file) != OK:
					return "unexpected import " + file
				if meta.get_value("deps", "source_file", "") != file.get_basename():
					return "unexpected import source " + file
				var target: String = meta.get_value("remap", "path", "")
				if not target.begins_with(IMPORTS) or not FileAccess.file_exists(target):
					return "missing import target " + file
				allowed_imports[target] = true
	for file in imported:
		if not allowed_imports.has(file):
			return "unreferenced import " + file
	return ""

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["local", "portable"]:
		_fail("expected mode and manifest path")
		return
	var local := args[0] == "local"
	if not local:
		var problem := _portable_error(args[1])
		if not problem.is_empty():
			_fail(problem)
			return
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(main) != OK:
		_fail("cannot start " + main)
		return
	for tick in 4: await physics_frame
	var menu := current_scene
	if not is_instance_valid(menu) or not menu.has_method("_activate_selection"):
		_fail("title menu missing")
		return
	var factory_index: int = menu.MENU_SCENES.find(FACTORY)
	var label_index := -1
	for i in menu.MENU_ITEMS.size():
		if "修理工厂" in menu.MENU_ITEMS[i]: label_index = i
	if (factory_index >= 0) != local or label_index != factory_index:
		_fail("factory menu mismatch in " + args[0])
		return
	var target := FACTORY if local else PUBLIC_STAGE
	var index: int = menu.MENU_SCENES.find(target)
	if index <= 0:
		_fail("missing playable entry " + target)
		return
	menu.selected_index = index
	menu._activate_selection()
	for tick in 10: await physics_frame
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != target:
		_fail("could not enter " + target)
		return
	var player := get_first_node_in_group("player")
	if not is_instance_valid(player) or player.using_original_zero_sprites != local:
		_fail("unexpected player art in " + args[0])
		return
	if local and (current_scene.zone != 0 or current_scene.map.grid.is_empty()):
		_fail("factory first zone did not load")
		return
	print("PACK CHECK PASS ", args[0], " scene=", target, " original_sprites=", local)
	quit(0)
