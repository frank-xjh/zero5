extends RefCounted

# Easy ground route, logical pixels. Special traversal has its own replay.
const WIDTH := 240
const HEIGHT := 160
const LANDING := 24
const MAX_GAP := 48
const MAX_RISE := 18
const MIN_OVERLAP := 4
const WARNING_TICKS := 24
const ACQUIRE_TICKS := 48
const MAX_VISIBLE := 2
const MAX_SENTRIES := 1

static func jump_error(a: Rect2, b: Rect2, view: Rect2) -> String:
	var gap := b.position.x - a.end.x
	if gap < 0 or gap > MAX_GAP or a.position.y-b.position.y > MAX_RISE:
		return "jump span"
	if b.size.x < LANDING * 2:
		return "runway"
	if not view.encloses(Rect2(b.position - Vector2(0,30),Vector2(LANDING,32))):
		return "blind landing"
	return ""

static func clear_sight(guard: Node2D, target: Node2D, camera: Camera2D) -> bool:
	if camera != null and absf(camera.get_screen_center_position().x - guard.global_position.x) > WIDTH/2 - 12:
		return false
	var source := guard.global_position + Vector2(0,-4)
	var ray := PhysicsRayQueryParameters2D.create(source, Vector2(target.global_position.x,source.y),1)
	return guard.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
