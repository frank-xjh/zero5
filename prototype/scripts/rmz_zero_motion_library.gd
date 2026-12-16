class_name RmzZeroMotionLibrary
extends RefCounted

const CATALOG_PATH := "res://assets_local/zero_mmz3/library/catalog.json"

static var _catalog: Dictionary = {}
static var _resource_cache: Dictionary = {}
static var _motion_cache: Dictionary = {}


static func load_motion(motion_id: int, submotion: int = 0) -> RmzSpriteMotion:
	var key := Vector2i(motion_id, submotion)
	if _motion_cache.has(key):
		return _motion_cache[key]
	var entry := motion_entry(motion_id, submotion)
	if entry.is_empty():
		return null
	var path := String(entry.get("resource", ""))
	if path.is_empty():
		return null
	if _resource_cache.has(path):
		return _resource_cache[path] as RmzSpriteMotion
	var motion := ResourceLoader.load(path, "RmzSpriteMotion") as RmzSpriteMotion
	if motion != null:
		_resource_cache[path] = motion
		_motion_cache[key] = motion
	return motion


static func motion_entry(motion_id: int, submotion: int = 0) -> Dictionary:
	var catalog := get_catalog()
	for motion_data: Variant in catalog.get("motions", []):
		if not motion_data is Dictionary or int(motion_data.get("motion_id", -1)) != motion_id:
			continue
		for submotion_data: Variant in motion_data.get("submotions", []):
			if submotion_data is Dictionary and int(submotion_data.get("submotion", -1)) == submotion:
				return submotion_data
	return {}


static func list_motions() -> Array:
	return get_catalog().get("motions", []).duplicate(true)


static func get_catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary and String(parsed.get("schema", "")) == "rmz3-zero-godot-library/v1":
		_catalog = parsed
	return _catalog


static func clear_cache() -> void:
	_catalog.clear()
	_resource_cache.clear()
	_motion_cache.clear()
