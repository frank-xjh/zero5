extends SceneTree

const ROOT := "res://assets_local/rmz3_world"

var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var file := FileAccess.open(ROOT + "/catalog.json", FileAccess.READ)
	_check(file != null, "world catalog exists")
	if file == null:
		_finish()
		return
	var catalog: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	_check(catalog is Dictionary, "world catalog parses")
	if not catalog is Dictionary:
		_finish()
		return

	_check(String(catalog.get("schema", "")) == "rmz3-world-source-library/v1", "world catalog schema is recognized")
	var backgrounds: Dictionary = catalog.get("backgrounds", {})
	var actors: Dictionary = catalog.get("actors", {})
	_check(int(backgrounds.get("tileset_png_count", 0)) == 256, "all tileset PNGs are catalogued")
	_check(int(backgrounds.get("transparent_tileset_png_count", 0)) == 101, "lime-key tilesets were made transparent")
	_check((backgrounds.get("stages", []) as Array).size() == 18, "all stage map groups are catalogued")
	_check(int(backgrounds.get("stage_binary_count", 0)) == 54, "screen/metatile/attribute binaries are present")
	_check(int(actors.get("dynamic_definition_count", 0)) == 44, "non-player dynamic actors are catalogued")
	_check(int(actors.get("static_definition_count", 0)) == 249, "static actors and effects are catalogued")

	var snow := load(ROOT + "/backgrounds/tilesets/snow/snow0.png") as Texture2D
	var hunter := load(ROOT + "/actors/static/enemy/pantheon_hunter/sheet.png") as Texture2D
	var anubis := load(ROOT + "/actors/dynamic/anubis/sheet/0.png") as Texture2D
	_check(snow != null and snow.get_width() == 256, "representative background tileset loads")
	_check(hunter != null and hunter.get_height() == 480, "representative regular enemy sheet loads")
	_check(anubis != null, "representative boss sheet loads")
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("RMZ3 WORLD LIBRARY TEST PASS: 256 tilesets, 293 actor definitions")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
