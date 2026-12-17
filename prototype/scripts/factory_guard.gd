extends RmzClassicEnemy

# The private hunter export retains solid black around each OAM piece.
# Apply the key only to the factory actors, leaving the source resources intact.
static var keyed: ShaderMaterial

func _ready() -> void:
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
	if not super(minf(max_x,105),minf(max_y,23)): return false
	var muzzle := global_position + Vector2(direction*13,-21)
	var ray := PhysicsRayQueryParameters2D.create(muzzle,target.global_position,1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
