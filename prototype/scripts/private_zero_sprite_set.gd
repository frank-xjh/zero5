class_name PrivateZeroSpriteSet
extends RefCounted

const RMZ_SPRITE_MOTION := preload("res://scripts/rmz_sprite_motion.gd")

const FRAME_ROOT := "res://assets_local/zero_mmz3/frames"
const MANIFEST_PATH := "res://assets_local/zero_mmz3/oam_reference/manifest.json"
const SABER_EFFECT_RESOURCE_ROOT := "res://assets_local/zero_mmz3/resources/saber_effects"
const SABER_EFFECT_RESOURCE_IDS := [
	"saber_1",
	"saber_2",
	"saber_3",
	"saber_charge",
	"saber_walk",
	"saber_dash",
	"saber_air",
	"saber_air_end",
	"saber_air_charge",
	"saber_wall",
	"saber_wall_charge",
]
const SABER_EFFECT_VISUAL_MAP := {
	"saber_1": "saber_1",
	"saber_2": "saber_2",
	"saber_3": "saber_3",
	"saber_charge": "saber_charge",
	"saber_run_1": "saber_walk",
	"saber_run_2": "saber_walk",
	"saber_dash": "saber_dash",
	"saber_air": "saber_air",
	"saber_air_hold": "saber_air",
	"saber_air_end": "saber_air_end",
	"saber_air_charge": "saber_air_charge",
	"saber_wall": "saber_wall",
	"saber_wall_charge": "saber_wall_charge",
}
const MOVEMENT_FRAME_COUNTS := {
	"idle": 4,
	"run": 11,
	"dash": 3,
	"jump": 10,
	# Legacy TSR extraction; exact wall motions are loaded separately when present.
	"wall": 7,
	"hurt": 6,
}
const EXACT_WALL_FRAME_COUNTS := {
	"wall_base": 14,
	"wall_jump_dash": 10,
}
const WEAPON_FRAME_COUNTS := {
	"buster_idle": 10,
	"buster_run": 33,
	"buster_dash": 9,
	"buster_air": 16,
	"buster_wall": 8,
	"saber_run_1": 11,
	"saber_run_2": 11,
	"saber_1": 9,
	"saber_2": 9,
	"saber_3": 11,
	"saber_dash": 7,
	"saber_air": 11,
	"saber_charge": 10,
}

const WALL_SLIDE_TRACK := [
	0, 0,
	1, 1, 1,
	2, 2, 2,
	3, 3, 3, 3,
	4, 4, 4, 4, 4, 4,
	5, 5, 5, 5, 5, 5,
	6, 6, 6, 6, 6, 6,
	7, 7, 7, 7, 7, 7,
]
const WALL_JUMP_TRACK := [
	8, 8, 8, 8,
	9, 9, 9,
	10, 10, 10,
	11, 11, 11,
	12, 12, 12,
]
const WALL_DASH_JUMP_TRACK := [
	3, 3,
	4, 4,
	5, 5, 5, 5,
	6, 6, 6, 6,
	7, 7, 7, 7,
	8, 8, 8, 8,
]
const WALL_DASH_JUMP_PROMOTED_TRACK := [
	4, 4, 4, 4,
	5, 5, 5, 5,
	6, 6, 6, 6,
	7, 7, 7, 7,
	8, 8, 8, 8,
]

# Saber tracks follow RMZ3's animation sequences. Buster tracks adapt the
# original three phases to the prototype's shorter cooldown. Values select an
# exact composed metasprite; array indices are elapsed 60 Hz logic ticks.
const SABER_TRACKS := {
	"saber_1": [0, 0, 1, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6, 6, 7, 7, 8, 8],
	"saber_2": [1, 2, 2, 2, 3, 3, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7],
	"saber_3": [0, 0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 5, 7, 7, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 8, 8, 8, 8, 9, 9, 9, 9],
	"saber_dash": [0, 0, 1, 2, 3, 3, 3, 3, 5, 5, 5, 5, 4, 4, 4, 4, 6, 6, 6, 6],
	"saber_air": [0, 0, 1, 2, 3, 3, 3, 3, 4, 4, 5, 5, 10, 10, 10, 10, 10, 10],
	"saber_air_hold": [7, 7, 7, 7, 9, 9, 9, 9, 8, 8, 8, 8, 6, 6, 6, 6],
	"saber_air_end": [5, 5, 10, 10, 10, 10, 10, 10],
	"saber_charge": [0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 5, 5, 6, 6, 7, 7, 7, 7, 8, 8, 8, 8, 4, 4, 9, 9],
	"saber_air_charge": [0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 4, 4, 6, 6, 5, 5, 10, 10, 10, 10, 10, 10],
	"saber_wall": [0, 0, 6, 8, 7, 7, 11, 11, 12, 12, 9, 9, 9, 9, 10, 10, 10, 10, 5, 5, 5, 5, 5, 5],
	"saber_wall_charge": [0, 0, 0, 0, 0, 0, 6, 6, 7, 7, 8, 8, 8, 8, 11, 11, 12, 12, 9, 9, 10, 10, 10, 10, 5, 5, 5, 5],
}
const SABER_ANIMATIONS := {
	"saber_1": "saber_1",
	"saber_2": "saber_2",
	"saber_3": "saber_3",
	"saber_dash": "saber_dash",
	"saber_air": "saber_air",
	"saber_air_hold": "saber_air",
	"saber_air_end": "saber_air",
	"saber_charge": "saber_charge",
	"saber_air_charge": "saber_air",
	"saber_wall": "saber_wall",
	"saber_wall_charge": "saber_wall",
}
const BUSTER_TRACKS := {
	"idle": [2, 2, 3, 3, 3, 3, 1, 1, 1, 1],
	"dash": [1, 1, 2, 2, 2, 2, 3, 3, 3, 3],
	"air": [5, 5, 1, 1, 1, 1, 2, 2, 2, 2],
	"wall": [2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7],
}
const BUSTER_RUN_PHASES := [
	[30, 0, 3, 6, 9, 12, 15, 18, 21, 24, 27],
	[31, 1, 4, 7, 10, 13, 16, 19, 22, 25, 28],
	[32, 2, 5, 8, 11, 14, 17, 20, 23, 26, 29],
]
const RUN_GAIT_FRAMES := [10, 5, 6, 7, 8, 9, 0, 1, 2, 3, 4]
const SABER_AIR_END_VISUAL_TICK := 10
const SABER_AIR_CHARGE_BRIDGE_TICK := 18
const SABER_AIR_CHARGE_END_VISUAL_TICK := 19

var available := false
var weapon_frames_available := false
var exact_wall_frames_available := false
var wall_saber_frames_available := false
var saber_walk_effect_frames_available := false
var saber_effect_resources_available := false
var animations: Dictionary = {}
var saber_effect_motions: Dictionary = {}


func load_frames() -> bool:
	animations.clear()
	saber_effect_motions.clear()
	available = false
	weapon_frames_available = false
	exact_wall_frames_available = false
	wall_saber_frames_available = false
	saber_walk_effect_frames_available = false
	saber_effect_resources_available = _load_saber_effect_resources()
	saber_walk_effect_frames_available = has_saber_effect_for_visual("saber_run_1")
	for animation: String in MOVEMENT_FRAME_COUNTS:
		if not _load_animation(animation, int(MOVEMENT_FRAME_COUNTS[animation])):
			animations.clear()
			return false
	available = true
	exact_wall_frames_available = true
	for animation: String in EXACT_WALL_FRAME_COUNTS:
		if not _load_animation(animation, int(EXACT_WALL_FRAME_COUNTS[animation])):
			exact_wall_frames_available = false
			for wall_animation: String in EXACT_WALL_FRAME_COUNTS:
				animations.erase(wall_animation)
			break
	weapon_frames_available = true
	for animation: String in WEAPON_FRAME_COUNTS:
		if not _load_animation(animation, int(WEAPON_FRAME_COUNTS[animation])):
			weapon_frames_available = false
			for weapon_animation: String in WEAPON_FRAME_COUNTS:
				animations.erase(weapon_animation)
			break
	if weapon_frames_available:
		wall_saber_frames_available = _load_animation("saber_wall", 16)
	return true


func _load_saber_effect_resources() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var manifest_sha256 := FileAccess.get_sha256(MANIFEST_PATH)
	for resource_id: String in SABER_EFFECT_RESOURCE_IDS:
		var resource_path := "%s/%s.tres" % [SABER_EFFECT_RESOURCE_ROOT, resource_id]
		if not ResourceLoader.exists(resource_path):
			continue
		var motion := ResourceLoader.load(resource_path, "RmzSpriteMotion") as RmzSpriteMotion
		if motion == null or not motion.validate():
			continue
		if String(motion.resource_id) != resource_id:
			continue
		if motion.source_manifest_sha256 != manifest_sha256:
			continue
		saber_effect_motions[resource_id] = motion
	return saber_effect_motions.size() == SABER_EFFECT_RESOURCE_IDS.size()


func _load_animation(animation: String, frame_count: int) -> bool:
	var frames: Array[Texture2D] = []
	for frame_index in frame_count:
		var path := "%s/%s_%02d.png" % [FRAME_ROOT, animation, frame_index]
		if not ResourceLoader.exists(path):
			return false
		var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture == null:
			return false
		frames.append(texture)
	animations[animation] = frames
	return true


func pose_data_for(state: String, vertical_speed: float, dash_ticks: int, hurt_ticks: int, physics_frame: int) -> Dictionary:
	if not available:
		return {}
	var animation := "idle"
	var frame_index := 0
	match state:
		"idle":
			frame_index = (physics_frame / 9 as int) % 4
		"run":
			# Running requires the player-owned gait slot; do not reintroduce a
			# global physics-frame clock through this generic pose entry point.
			return {}
		"dash":
			animation = "dash"
			frame_index = mini(2, maxi(0, (FeelTuning.DASH_TICKS - dash_ticks) / 4 as int))
		"jump":
			animation = "jump"
			frame_index = clampi(int((vertical_speed + 300.0) / 55.0), 0, 5)
		"fall":
			animation = "jump"
			frame_index = 6 + clampi(int(vertical_speed / 120.0), 0, 3)
		"wall":
			animation = "wall"
			frame_index = 0
		"wall_jump", "wall_dash_jump":
			animation = "jump"
			frame_index = clampi(int((vertical_speed + 300.0) / 55.0), 0, 5)
		"hurt":
			animation = "hurt"
			frame_index = clampi((FeelTuning.HURT_TICKS - hurt_ticks) / 3 as int, 0, 5)
		_:
			frame_index = 1
	return _pose_data(animation, frame_index)


func wall_pose_data_for(visual_kind: String, visual_tick: int) -> Dictionary:
	var frame_index := wall_frame_index_for(visual_kind, visual_tick)
	if frame_index < 0:
		return {}
	if exact_wall_frames_available:
		var animation := "wall_jump_dash" if visual_kind.begins_with("dash_") else "wall_base"
		return _pose_data(animation, frame_index)
	if visual_kind == "slide":
		return _pose_data("wall", mini(frame_index, 6))
	return {}


func wall_frame_index_for(visual_kind: String, visual_tick: int) -> int:
	match visual_kind:
		"slide":
			return _track_frame(WALL_SLIDE_TRACK, visual_tick, 12)
		"jump":
			return _track_frame(WALL_JUMP_TRACK, visual_tick, 4)
		"jump_turn":
			return 13 if visual_tick < 4 else -1
		"dash_jump":
			return _track_frame(WALL_DASH_JUMP_TRACK, visual_tick, 4)
		"dash_jump_promoted":
			return _track_frame(WALL_DASH_JUMP_PROMOTED_TRACK, visual_tick, 4)
		"dash_jump_turn":
			return 9 if visual_tick < 4 else -1
	return -1


func saber_pose_data_for(visual_kind: String, visual_tick: int, gait_frame: int = -1) -> Dictionary:
	if not weapon_frames_available:
		return {}
	if visual_kind in ["saber_run_1", "saber_run_2"]:
		if gait_frame < 0:
			return {}
		return _pose_data(visual_kind, saber_run_frame_index_for(gait_frame))
	if not SABER_TRACKS.has(visual_kind):
		return {}
	var animation := String(SABER_ANIMATIONS[visual_kind])
	return _pose_data(animation, saber_frame_index_for(visual_kind, visual_tick))


func saber_frame_index_for(visual_kind: String, visual_tick: int) -> int:
	if not SABER_TRACKS.has(visual_kind):
		return -1
	var track: Array = SABER_TRACKS[visual_kind]
	return int(track[clampi(visual_tick, 0, track.size() - 1)])


func saber_run_frame_index_for(gait_frame: int) -> int:
	return run_frame_index_for(gait_frame)


func run_pose_data_for(gait_frame: int) -> Dictionary:
	if not available:
		return {}
	return _pose_data("run", run_frame_index_for(gait_frame))


func saber_walk_effect_pose_data_for(visual_tick: int) -> Dictionary:
	var pose_data := saber_effect_pose_data_for("saber_run_1", visual_tick)
	if int(pose_data.get("frame", -1)) < 0:
		return {}
	return pose_data


func has_saber_effect_for_visual(visual_kind: String) -> bool:
	if not SABER_EFFECT_VISUAL_MAP.has(visual_kind):
		return false
	if not saber_effect_motions.has(String(SABER_EFFECT_VISUAL_MAP[visual_kind])):
		return false
	if visual_kind == "saber_air_charge":
		return saber_effect_motions.has("saber_air") \
			and saber_effect_motions.has("saber_air_end")
	return true


func saber_effect_resource_for_id(resource_id: String) -> RmzSpriteMotion:
	return saber_effect_motions.get(resource_id) as RmzSpriteMotion


func saber_effect_pose_data_for(visual_kind: String, visual_tick: int) -> Dictionary:
	if not has_saber_effect_for_visual(visual_kind):
		return {}
	var resource_id := String(SABER_EFFECT_VISUAL_MAP[visual_kind])
	var motion := saber_effect_resource_for_id(resource_id)
	var source_tick := visual_tick
	# The hold state jumps directly to DM098's loop; the ending state owns its
	# separate submotion so neither phase depends on an arbitrary total duration.
	if visual_kind == "saber_air_hold":
		source_tick = motion.display_delay_ticks + motion.loop_start_tick + visual_tick
	elif visual_kind == "saber_air_charge":
		if visual_tick == SABER_AIR_CHARGE_BRIDGE_TICK:
			motion = saber_effect_resource_for_id("saber_air")
			resource_id = "saber_air"
			source_tick = motion.display_delay_ticks + motion.loop_start_tick
		elif visual_tick >= SABER_AIR_CHARGE_END_VISUAL_TICK:
			motion = saber_effect_resource_for_id("saber_air_end")
			resource_id = "saber_air_end"
			source_tick = visual_tick - SABER_AIR_CHARGE_END_VISUAL_TICK
	var frame_index := motion.frame_index_at_tick(source_tick)
	return {
		"available": true,
		"visual_kind": visual_kind,
		"resource_id": resource_id,
		"source_tick": source_tick,
		"frame": frame_index,
		"texture": motion.texture_at_tick(source_tick),
		"pivot": motion.pivot,
		"source_facing": motion.source_facing,
	}


func run_frame_index_for(gait_frame: int) -> int:
	return int(RUN_GAIT_FRAMES[posmod(gait_frame, RUN_GAIT_FRAMES.size())])


func run_gait_slot_for_tick(gait_tick: int) -> int:
	var command_tick := maxi(0, gait_tick) / 4 as int
	if command_tick == 0:
		return 0
	return 1 + (command_tick - 1) % (RUN_GAIT_FRAMES.size() - 1)


func buster_pose_data_for(motion_kind: String, visual_tick: int, gait_frame: int) -> Dictionary:
	if not weapon_frames_available:
		return {}
	if motion_kind == "run":
		var track_tick := clampi(visual_tick, 0, FeelTuning.BUSTER_COOLDOWN_TICKS - 1)
		var phase := 0 if track_tick < 2 else (1 if track_tick < 6 else 2)
		var phase_frames: Array = BUSTER_RUN_PHASES[phase]
		var frame_index := int(phase_frames[clampi(gait_frame, 0, phase_frames.size() - 1)])
		return _pose_data("buster_run", frame_index)
	var normalized_kind := motion_kind if BUSTER_TRACKS.has(motion_kind) else "idle"
	return _pose_data("buster_%s" % normalized_kind, buster_frame_index_for(normalized_kind, visual_tick))


func buster_frame_index_for(motion_kind: String, visual_tick: int) -> int:
	var normalized_kind := motion_kind if BUSTER_TRACKS.has(motion_kind) else "idle"
	var track: Array = BUSTER_TRACKS[normalized_kind]
	return int(track[clampi(visual_tick, 0, track.size() - 1)])


func _track_frame(track: Array, visual_tick: int, loop_start: int) -> int:
	var track_tick := maxi(0, visual_tick)
	if track_tick >= track.size():
		track_tick = loop_start + (track_tick - loop_start) % (track.size() - loop_start)
	return int(track[track_tick])


func _pose_data(animation: String, frame_index: int) -> Dictionary:
	if not animations.has(animation):
		return {}
	var frames: Array = animations[animation]
	var safe_frame := clampi(frame_index, 0, frames.size() - 1)
	return {
		"animation": animation,
		"frame": safe_frame,
		"texture": frames[safe_frame] as Texture2D,
	}


func pose_for(state: String, vertical_speed: float, dash_ticks: int, hurt_ticks: int, physics_frame: int) -> Texture2D:
	var pose_data := pose_data_for(state, vertical_speed, dash_ticks, hurt_ticks, physics_frame)
	return pose_data.get("texture") as Texture2D
