class_name RmzSpriteMotion
extends Resource

const INVALID_FRAME_INDEX := -1
const SOURCE_FACING_LEFT := -1
const SOURCE_FACING_RIGHT := 1

@export var resource_id: StringName = &""
@export var motion_id: int = -1
@export var source_motion: String = ""
@export var source_submotion: int = 0
@export var source_set: String = ""
@export var source_manifest_sha256: String = ""
@export var frames: Array[Texture2D] = []
@export var tick_track: PackedInt32Array = PackedInt32Array()
@export var pivot: Vector2i = Vector2i(50, 72)
@export_enum("Left:-1", "Right:1") var source_facing: int = SOURCE_FACING_LEFT
@export_range(0, 255, 1) var display_delay_ticks: int = 0
# -1 ends after the expanded track. A non-negative value loops from that Tick,
# matching RMZ animation AC_GOTO commands without discarding their intro.
@export var loop_start_tick: int = -1


func duration() -> int:
	return display_delay_ticks + tick_track.size()


func frame_index_at_tick(tick: int) -> int:
	if tick < display_delay_ticks or tick_track.is_empty():
		return INVALID_FRAME_INDEX
	var track_tick := tick - display_delay_ticks
	if track_tick >= tick_track.size():
		if loop_start_tick < 0 or loop_start_tick >= tick_track.size():
			return INVALID_FRAME_INDEX
		var loop_length := tick_track.size() - loop_start_tick
		track_tick = loop_start_tick + (track_tick - tick_track.size()) % loop_length
	var frame_index := tick_track[track_tick]
	if frame_index < 0 or frame_index >= frames.size():
		return INVALID_FRAME_INDEX
	return frame_index


func texture_at_tick(tick: int) -> Texture2D:
	var frame_index := frame_index_at_tick(tick)
	if frame_index == INVALID_FRAME_INDEX:
		return null
	return frames[frame_index]


func is_finished_at_tick(tick: int) -> bool:
	if tick < 0 or loop_start_tick >= 0:
		return false
	return tick >= duration()


func validate() -> bool:
	return validation_errors().is_empty()


func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if String(resource_id).strip_edges().is_empty():
		errors.append("resource_id must not be empty")
	if motion_id < 0:
		errors.append("motion_id must be non-negative")
	if source_motion.strip_edges().is_empty():
		errors.append("source_motion must not be empty")
	if source_submotion < 0:
		errors.append("source_submotion must be non-negative")
	if source_set.strip_edges().is_empty():
		errors.append("source_set must not be empty")
	if source_manifest_sha256.length() != 64 or not source_manifest_sha256.is_valid_hex_number(false):
		errors.append("source_manifest_sha256 must be a 64-character SHA-256")
	if source_facing != SOURCE_FACING_LEFT and source_facing != SOURCE_FACING_RIGHT:
		errors.append("source_facing must be -1 (left) or 1 (right)")
	if display_delay_ticks < 0:
		errors.append("display_delay_ticks must be non-negative")
	if frames.is_empty():
		errors.append("frames must not be empty")
	else:
		for frame_index in frames.size():
			if frames[frame_index] == null:
				errors.append("frames[%d] must not be null" % frame_index)
	if tick_track.is_empty():
		errors.append("tick_track must not be empty")
	else:
		if loop_start_tick < -1 or loop_start_tick >= tick_track.size():
			errors.append("loop_start_tick must be -1 or reference an expanded Tick")
		for track_tick in tick_track.size():
			var frame_index := tick_track[track_tick]
			if frame_index < 0 or frame_index >= frames.size():
				errors.append(
					"tick_track[%d] references frame %d outside [0, %d)"
					% [track_tick, frame_index, frames.size()]
				)
	return errors
