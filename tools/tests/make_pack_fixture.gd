extends SceneTree
# Repack the mounted portable game with one harmless extra file. Never write
# fixtures to the project or add a test-only path to the production packer.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var pack := PCKPacker.new()
	if args.size() != 3 or pack.pck_start(args[0]) != OK:
		quit(1)
		return
	var pending := ["res://"]
	while not pending.is_empty():
		var path: String = pending.pop_back()
		for sub in DirAccess.get_directories_at(path):
			pending.append(path.path_join(sub))
		for name in DirAccess.get_files_at(path):
			var file := path.path_join(name)
			if pack.add_file(file, file) != OK:
				quit(1)
				return
	if pack.add_file(args[1], args[2]) != OK or pack.flush() != OK:
		quit(1)
		return
	quit(0)
