class_name RmzSaberHitboxLibrary
extends RefCounted

# Geometry transcribed from RMZ3's src/weapon/saber.c. Coordinates are relative
# to the original weapon entity origin. The extracted art uses the same origin.
const SOURCE_FACING := -1

const ACTION_ALIASES := {
	"saber_run_1": "saber_walk",
	"saber_run_2": "saber_walk",
}

const ACTIONS := {
	"saber_ladder": {
		"delay": 2,
		"command_ticks": [1, 1, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(-28, -14), "size": Vector2(30, 26)},
			{"center": Vector2(-46, -13), "size": Vector2(10, 17)},
			{"center": Vector2(-28, -5), "size": Vector2(30, 9)},
		],
		"command_box_ids": [[0, 1], [0, 1], [1, 2], [2], [], []],
	},
	"saber_ladder_charge": {
		"delay": 0,
		"command_ticks": [2, 4, 2, 2, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(-30, -32), "size": Vector2(30, 74)},
			{"center": Vector2(-54, -29), "size": Vector2(20, 44)},
		],
		"command_box_ids": [[], [], [0, 1], [0, 1], [0, 1], [0, 1], [0, 1], [0, 1], []],
	},
	"saber_1": {
		"delay": 0,
		"command_ticks": [1, 1, 2, 2, 2, 4, 2, 2],
		"boxes": [
			{"center": Vector2(-32, -18), "size": Vector2(38, 26)},
			{"center": Vector2(-8, -34), "size": Vector2(58, 8)},
			{"center": Vector2(13, -33), "size": Vector2(16, 10)},
		],
		"command_box_ids": [[0, 1], [0, 1], [1], [2], [], [], [], []],
	},
	"saber_2": {
		"delay": 0,
		"command_ticks": [1, 1, 2, 2, 2, 4, 4],
		"boxes": [
			{"center": Vector2(-15, -34), "size": Vector2(56, 14)},
			{"center": Vector2(-39, -18), "size": Vector2(26, 22)},
			{"center": Vector2(-22, 0), "size": Vector2(47, 14)},
			{"center": Vector2(-14, 1), "size": Vector2(30, 14)},
		],
		"command_box_ids": [[0, 1, 2], [0, 1, 2], [2], [3], [], [], []],
	},
	"saber_3": {
		"delay": 0,
		"command_ticks": [2, 2, 2, 2, 1, 1, 2, 2, 4, 4, 4],
		"boxes": [
			{"center": Vector2(6, -2), "size": Vector2(8, 16)},
			{"center": Vector2(19, -17), "size": Vector2(9, 18)},
			{"center": Vector2(20, -28), "size": Vector2(14, 36)},
			{"center": Vector2(0, -49), "size": Vector2(34, 12)},
			{"center": Vector2(-30, -49), "size": Vector2(28, 12)},
			{"center": Vector2(-42, -25), "size": Vector2(23, 34)},
			{"center": Vector2(-33, -3), "size": Vector2(29, 10)},
		],
		"command_box_ids": [[0], [1], [1], [1], [2, 3, 4, 5, 6], [2, 3, 4, 5, 6], [4, 5, 6], [6], [], [], []],
	},
	"saber_walk": {
		"delay": 0,
		"command_ticks": [1, 1, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(-33, -21), "size": Vector2(18, 21)},
			{"center": Vector2(5, -33), "size": Vector2(57, 11)},
			{"center": Vector2(-33, -21), "size": Vector2(18, 21)},
			{"center": Vector2(5, -33), "size": Vector2(57, 11)},
			{"center": Vector2(22, -33), "size": Vector2(22, 11)},
		],
		"command_box_ids": [[0, 1], [0, 1], [2, 3], [3], [], [], []],
	},
	"saber_dash": {
		"delay": 0,
		"command_ticks": [1, 1, 2, 2, 4, 2, 2],
		"boxes": [
			{"center": Vector2(-22, -24), "size": Vector2(52, 20)},
			{"center": Vector2(-38, -7), "size": Vector2(19, 16)},
			{"center": Vector2(-9, 2), "size": Vector2(42, 10)},
			{"center": Vector2(7, 2), "size": Vector2(12, 10)},
		],
		"command_box_ids": [[0, 1, 2], [0, 1, 2], [1, 2], [2], [3], [], []],
	},
	"saber_air": {
		"delay": 2,
		"command_ticks": [1, 1, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(-2, -34), "size": Vector2(42, 22)},
			{"center": Vector2(-32, -30), "size": Vector2(18, 20)},
			{"center": Vector2(-25, -8), "size": Vector2(31, 24)},
			{"center": Vector2(-19, -1), "size": Vector2(21, 10)},
		],
		"command_box_ids": [[0, 1, 2], [0, 1, 2], [1, 2], [2], [3], [3], [3]],
	},
	"saber_wall": {
		"delay": 0,
		"command_ticks": [1, 1, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(16, -32), "size": Vector2(46, 12)},
			{"center": Vector2(36, -16), "size": Vector2(18, 21)},
			{"center": Vector2(23, 0), "size": Vector2(36, 12)},
			{"center": Vector2(15, 0), "size": Vector2(19, 9)},
		],
		"command_box_ids": [[0, 1, 2], [0, 1, 2], [1, 2], [2], [3], []],
	},
	"saber_charge": {
		"delay": 0,
		"command_ticks": [2, 4, 2, 2, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(18, -24), "size": Vector2(8, 8)},
			{"center": Vector2(-9, -25), "size": Vector2(50, 24)},
			{"center": Vector2(-30, -14), "size": Vector2(22, 36)},
			{"center": Vector2(-55, -30), "size": Vector2(30, 60)},
		],
		"command_box_ids": [[0], [0], [1, 2, 3], [2, 3], [2, 3], [2, 3], [2, 3], [2, 3], []],
	},
	"saber_air_charge": {
		"delay": 0,
		"command_ticks": [2, 4, 2, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(5, -15), "size": Vector2(8, 8)},
			{"center": Vector2(-5, -38), "size": Vector2(30, 14)},
			{"center": Vector2(-30, -30), "size": Vector2(22, 70)},
			{"center": Vector2(-49, -27), "size": Vector2(20, 42)},
		],
		"command_box_ids": [[0], [0], [1, 2, 3], [2, 3], [2, 3], [2, 3], [2, 3], [2, 3]],
	},
	"saber_wall_charge": {
		"delay": 0,
		"command_ticks": [2, 4, 2, 2, 2, 2, 2, 2, 2],
		"boxes": [
			{"center": Vector2(22, -32), "size": Vector2(34, 74)},
			{"center": Vector2(49, -31), "size": Vector2(20, 44)},
		],
		"command_box_ids": [[], [], [0, 1], [0, 1], [0, 1], [0, 1], [0, 1], [0, 1], []],
	},
}


static func has_action(visual_kind: String) -> bool:
	return visual_kind in ["saber_air_hold", "saber_air_end"] \
		or ACTIONS.has(_normalized_action(visual_kind))


static func sample_for_tick(visual_kind: String, visual_tick: int, attack_facing: int) -> Dictionary:
	var safe_tick := maxi(0, visual_tick)
	var normalized_facing := -1 if attack_facing < 0 else 1
	if visual_kind == "saber_air_end":
		return _sample("saber_air_end", -1, [], normalized_facing)
	if visual_kind == "saber_air_hold":
		var hold_command := 4 + (safe_tick / 2 as int) % 3
		return _sample("saber_air", hold_command, [3], normalized_facing)
	if visual_kind == "saber_air_charge" and safe_tick == 18:
		return _sample("saber_air", 4, [3], normalized_facing)
	if visual_kind == "saber_air_charge" and safe_tick >= 19:
		return _sample("saber_air_end", -1, [], normalized_facing)

	var action := _normalized_action(visual_kind)
	if not ACTIONS.has(action):
		return _sample(action, -1, [], normalized_facing)
	var action_data: Dictionary = ACTIONS[action]
	var command := _command_for_tick(action_data, safe_tick)
	if command < 0:
		return _sample(action, -1, [], normalized_facing)
	var command_box_ids: Array = action_data["command_box_ids"]
	return _sample(action, command, command_box_ids[command] as Array, normalized_facing)


static func boxes_for_tick(visual_kind: String, visual_tick: int, attack_facing: int) -> Array[Dictionary]:
	return sample_for_tick(visual_kind, visual_tick, attack_facing)["boxes"] as Array[Dictionary]


static func bounds_for_tick(visual_kind: String, visual_tick: int, attack_facing: int) -> Rect2:
	var boxes := boxes_for_tick(visual_kind, visual_tick, attack_facing)
	if boxes.is_empty():
		return Rect2()
	var first: Dictionary = boxes[0]
	var first_size: Vector2 = first["size"]
	var bounds := Rect2((first["center"] as Vector2) - first_size * 0.5, first_size)
	for index in range(1, boxes.size()):
		var box: Dictionary = boxes[index]
		var size: Vector2 = box["size"]
		bounds = bounds.merge(Rect2((box["center"] as Vector2) - size * 0.5, size))
	return bounds


static func _normalized_action(visual_kind: String) -> String:
	return String(ACTION_ALIASES.get(visual_kind, visual_kind))


static func _command_for_tick(action_data: Dictionary, visual_tick: int) -> int:
	var local_tick := visual_tick - int(action_data["delay"])
	if local_tick < 0:
		return -1
	var command_ticks: Array = action_data["command_ticks"]
	for command in command_ticks.size():
		var duration := int(command_ticks[command])
		if local_tick < duration:
			return command
		local_tick -= duration
	return -1


static func _sample(action: String, command: int, box_ids: Array, attack_facing: int) -> Dictionary:
	var boxes: Array[Dictionary] = []
	if ACTIONS.has(action):
		var source_boxes: Array = ACTIONS[action]["boxes"]
		var mirror := float(attack_facing) / float(SOURCE_FACING)
		for box_id_variant: Variant in box_ids:
			var box_id := int(box_id_variant)
			var source_box: Dictionary = source_boxes[box_id]
			var source_center: Vector2 = source_box["center"]
			boxes.append({
				"center": Vector2(source_center.x * mirror, source_center.y),
				"size": source_box["size"] as Vector2,
				"source_box": box_id,
			})
	return {
		"source_action": action,
		"source_command": command,
		"attack_facing": attack_facing,
		"boxes": boxes,
	}
