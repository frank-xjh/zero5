extends RefCounted

# A saved position is a known safe floor point. Never trust arbitrary coordinates.
const SPAWNS := [32, 495, 987, 1560]
const RELAYS := [0, 1, 2, 3]

static func valid(world: Dictionary, spawn: Array) -> bool:
	var index := SPAWNS.find(int(spawn[0]))
	if index < 0 or spawn[0] != SPAWNS[index] or spawn[1] != 125:
		return false
	if world.get("relays") != RELAYS[index] or not world.get("clear") is bool:
		return false
	if world.clear and index != 3:
		return false
	for field in ["taken", "defeated", "ticks"]:
		var value: Variant = world.get(field)
		if not (value is float or value is int) or not is_finite(value) or value < 0 or value > 2147483647 or value != int(value):
			return false
	return true
