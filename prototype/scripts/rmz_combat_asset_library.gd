class_name RmzCombatAssetLibrary
extends RefCounted

const RESOURCE_ROOT := "res://assets_local/zero_mmz3/resources/combat_effects"
const MANIFEST_PATH := "res://assets_local/zero_mmz3/oam_reference/manifest.json"
const RESOURCE_IDS := [
	"buster_normal",
	"buster_semi_spawn",
	"buster_semi_flight",
	"buster_full_spawn",
	"buster_full_flight",
	"charge_main_semi",
	"charge_main_full",
	"charge_sub_semi",
	"charge_sub_full",
]

var available := false
var motions: Dictionary = {}


func load_resources() -> bool:
	motions.clear()
	available = false
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var manifest_sha256 := FileAccess.get_sha256(MANIFEST_PATH)
	for resource_id: String in RESOURCE_IDS:
		var resource_path := "%s/%s.tres" % [RESOURCE_ROOT, resource_id]
		if not ResourceLoader.exists(resource_path):
			return false
		var motion := ResourceLoader.load(resource_path, "RmzSpriteMotion") as RmzSpriteMotion
		if motion == null or not motion.validate():
			return false
		if String(motion.resource_id) != resource_id or motion.source_manifest_sha256 != manifest_sha256:
			return false
		motions[resource_id] = motion
	available = motions.size() == RESOURCE_IDS.size()
	return available


func motion(resource_id: String) -> RmzSpriteMotion:
	return motions.get(resource_id) as RmzSpriteMotion


func pose_data(resource_id: String, visual_tick: int) -> Dictionary:
	var sprite_motion := motion(resource_id)
	if sprite_motion == null:
		return {}
	return {
		"resource_id": resource_id,
		"source_tick": visual_tick,
		"frame": sprite_motion.frame_index_at_tick(visual_tick),
		"texture": sprite_motion.texture_at_tick(visual_tick),
		"pivot": sprite_motion.pivot,
		"source_facing": sprite_motion.source_facing,
	}
