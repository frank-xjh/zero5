extends RmzClassicEnemy

const Rules := preload("res://scripts/runtime/route_rules.gd")
const HUD_HEIGHT := 16
const VIEW := Vector2(Rules.WIDTH, Rules.HEIGHT)

# The private hunter export retains solid black around each OAM piece.
# Apply the key only to the factory actors, leaving the source resources intact.
static var keyed: ShaderMaterial

func _ready() -> void:
	require_continuous_aim = true
	if not keyed:
		keyed = ShaderMaterial.new()
		keyed.shader = Shader.new()
		keyed.shader.code = """
shader_type canvas_item;
void fragment() {
	if (all(equal(COLOR.rgb, vec3(0.0)))) {
		COLOR.a = 0.0;
	}
}
"""
	material = keyed
	super()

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
