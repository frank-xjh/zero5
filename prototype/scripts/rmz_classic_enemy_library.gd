class_name RmzClassicEnemyLibrary
extends RefCounted

const CATALOG_PATH := "res://assets_local/rmz3_classic_enemies/catalog.json"

static var _catalog: Dictionary = {}
static var _cache: Dictionary = {}


static func load_motion(actor_id: StringName, submotion: int) -> RmzSpriteMotion:
	var key := "%s:%d" % [actor_id, submotion]
	if _cache.has(key):
		return _cache[key] as RmzSpriteMotion
	for actor_variant: Variant in catalog().get("actors", []):
		if not actor_variant is Dictionary or String(actor_variant.get("actor_id", "")) != String(actor_id):
			continue
		for motion_variant: Variant in actor_variant.get("submotions", []):
			if motion_variant is Dictionary and int(motion_variant.get("submotion", -1)) == submotion:
				var motion := load(String(motion_variant.get("resource", ""))) as RmzSpriteMotion
				if motion != null:
					_cache[key] = motion
				return motion
	return null


static func catalog() -> Dictionary:
	if not _catalog.is_empty():
		return _catalog
	var file := FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary and String(parsed.get("schema", "")) == "rmz3-classic-enemy-library/v1":
		_catalog = parsed
	return _catalog


static func clear_cache() -> void:
	_catalog.clear()
	_cache.clear()
