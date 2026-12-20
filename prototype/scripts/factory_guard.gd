extends RmzClassicEnemy

const Rules := preload("res://scripts/runtime/route_rules.gd")
const HUD_HEIGHT := 16
const VIEW := Vector2(Rules.WIDTH, Rules.HEIGHT)

# Black must become transparent before the OAM parts overlap. Keying a
# flattened frame leaves holes wherever a front tile erased the torso.
const ROOT := "res://assets_local/rmz3_world/actors/static/enemy/pantheon_hunter/"
const SOURCES := [ROOT+"metasprite.json", ROOT+"sheet.png"]
static var _frames: Array[Texture2D] = []

static func load_frames() -> bool:
	if not _frames.is_empty(): return true
	var data = JSON.parse_string(FileAccess.get_file_as_string(SOURCES[0]))
	if not data is Dictionary or data.get("data",[]).size() != 15: return false
	var sheet := Image.new()
	if sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCES[1])) != OK: return false
	sheet.convert(Image.FORMAT_RGBA8)
	for y in sheet.get_height():
		for x in sheet.get_width():
			if sheet.get_pixel(x,y) == Color.BLACK:
				sheet.set_pixel(x,y,Color.TRANSPARENT)
	var frames: Array[Texture2D] = []
	if not preload("res://scripts/runtime/factory_frames.gd").compose(
			data.data,[sheet],Vector2i(64,72),Vector2i(36,45),frames): return false
	_frames = frames
	return true

func _ready() -> void:
	require_continuous_aim = true
	super()

func _set_motion(submotion: int) -> void:
	if current_submotion == submotion: return
	super(submotion)
	if kind == Kind.PANTHEON_HUNTER and _motion and load_frames():
		# Preserve the cached motion used by other levels.
		_motion = _motion.duplicate()
		_motion.frames = _frames

func _target_in_front(max_x: float, max_y: float) -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree() or target.is_queued_for_deletion():
		return false
	if target is FeelPlayer and (target.death_ticks > 0 or target.hp <= 0):
		return false
	if not super(minf(max_x, 105), minf(max_y, 23)):
		return false
	var camera := get_viewport().get_camera_2d()
	if not camera:
		return false
	var hud := Vector2(0, HUD_HEIGHT)
	var view := Rect2(camera.get_screen_center_position() - VIEW / 2 + hud, VIEW - hud)
	var muzzle := global_position + Vector2(direction * 13, -21)
	if not view.has_point(muzzle) or not view.has_point(target.global_position):
		return false
	var ray := PhysicsRayQueryParameters2D.create(muzzle, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
