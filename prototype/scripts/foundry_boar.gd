extends ScrapBehemoth

const SHEET := preload("res://assets/foundry/boar.png")
const POSES := [Rect2i(84,66,602,396), Rect2i(791,80,656,382),
	Rect2i(58,577,728,365), Rect2i(834,533,647,422)]
const SIZES := [Vector2i(51,34), Vector2i(55,32), Vector2i(61,31), Vector2i(51,34)]
static var frames: Array[Texture2D] = []
var locked := -1
var grace := 0
var withdrawing := false
var phase_two := false
var armor_cooldown := 0

# Sample each atlas cell on the game pixel grid. Discard only the blue matte,
# preserving the dark purple outlines and teal core. Cache across retries.
static func prepare_frames() -> void:
	if not frames.is_empty():
		return
	var atlas := SHEET.get_image()
	for i in POSES.size():
		var cell: Rect2i = POSES[i]
		var size: Vector2i = SIZES[i]
		var frame := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		for y in size.y:
			for x in size.x:
				var uv := (Vector2(x,y) + Vector2(0.5,0.5)) / Vector2(size)
				var col := atlas.get_pixelv(cell.position + Vector2i(uv * Vector2(cell.size)))
				if col.b > col.g and col.g > col.r and col.b8 < 130 and col.b8 - col.r8 > 37 and col.g8 < 81:
					continue
				frame.set_pixel(x,y,col)
		frames.append(ImageTexture.create_from_image(frame))

func _ready() -> void:
	prepare_frames()
	contact_size = Vector2(36, 25)
	body_size = Vector2(44, 28)
	stalk_duration_ticks = 72
	windup_duration_ticks = 36
	charge_duration_ticks = 52
	recover_duration_ticks = 45
	volley_shot_count = 1
	volley_shot_interval_ticks = 24
	volley_end_lag_ticks = 32
	projectile_gravity = 0
	projectile_speed = 105
	super()
	_contact_area.collision_mask = 0
	_contact_area.monitorable = true
	_contact_area.set_meta("contact", contact_damage)

func can_touch() -> bool:
	if current_state == State.STALK and withdrawing:
		return false
	return not dead and current_state != State.RECOVER and grace == 0

func _physics_process(delta: float) -> void:
	armor_cooldown = maxi(0, armor_cooldown - 1)
	grace = maxi(0, grace - 1)
	super(delta)

func _tick_stalk() -> void:
	_face_target()
	var gap := absf(player_target.position.x - position.x)
	if gap > 45:
		withdrawing = false
	# Back out of a corner before winding up. Never walk through a stationary player.
	velocity.x = facing * (stalk_speed if gap > 100 else -44.0 if gap < 75 else 0.0)
	if state_ticks >= stalk_duration_ticks and gap >= 64:
		_enter_state(State.WINDUP)
	elif state_ticks >= stalk_duration_ticks + 30:
		# If pinned against a wall, leap away without a damaging point-blank rush.
		grace = charge_duration_ticks + 1
		velocity = Vector2(0, -280)
		_charge_direction = facing
		_enter_state(State.CHARGE)

func _tick_windup() -> void:
	velocity.x = 0
	if state_ticks == 1:
		locked = facing
		get_node("/root/SoundService").play("alarm")
	if state_ticks >= windup_duration_ticks:
		_charge_direction = locked
		_enter_state(State.CHARGE)

func _tick_charge() -> void:
	if grace > 0 and state_ticks > 39 and is_on_floor():
		_enter_state(State.RECOVER)
		velocity.x = 0
		return
	super()
	if current_state == State.RECOVER:
		velocity.x = 0

func _tick_recover() -> void:
	velocity.x = 0
	if state_ticks >= recover_duration_ticks:
		_face_target()
		if absf(player_target.position.x - position.x) < 65:
			withdrawing = true
			_enter_state(State.STALK)
		else:
			_enter_state(State.DEBRIS_VOLLEY)

func _tick_debris_volley() -> void:
	# Signal each volley for 24 ticks before the first shot.
	velocity.x = 0
	if state_ticks <= 24:
		_face_target()
		return
	if absf(player_target.position.x - position.x) < 48:
		_enter_state(State.STALK)
		return
	state_ticks -= 24
	super()
	if current_state == State.DEBRIS_VOLLEY:
		state_ticks += 24

func _spawn_debris(index: int) -> void:
	_face_target()
	super(index)
	var projectiles := get_tree().get_nodes_in_group("scrap_projectile")
	var bolt := projectiles.back() as ScrapProjectile
	bolt.collision_mask = 1
	bolt.life_ticks = 115

func take_damage(amount: int, source: Vector2, kind: String = "hit") -> void:
	if dead or not _is_player_weapon(kind) or amount <= 0:
		return
	# The recovery pose exposes the core. Hits during pursuit are still useful.
	var exposed := current_state == State.RECOVER
	if not exposed and armor_cooldown > 0:
		return
	var loss := amount if exposed else maxi(1, floori(amount * 0.5))
	armor_cooldown = 0 if exposed else 16
	super(loss, source, kind)
	var plates := ceili(hp / 8.0)
	if plates != armor_plates:
		armor_plates = plates
		armor_changed.emit(plates, MAX_ARMOR_PLATES)
		get_node("/root/SoundService").play("impact")
	if not phase_two and hp <= 16:
		phase_two = true
		volley_shot_count = 2
		stalk_duration_ticks = 57
		windup_duration_ticks = 30

func _draw() -> void:
	if dead:
		_draw_defeat()
		return
	var pose := 0
	if current_state == State.WINDUP:
		pose = 1
	elif current_state == State.CHARGE:
		pose = 2
	elif current_state == State.RECOVER:
		pose = 3
	var tex := frames[pose]
	var bounce := 1 if current_state == State.STALK and state_ticks % 18 < 8 else 0
	var tint := Color(2.3,2.3,2.3) if flash_ticks % 2 else Color.WHITE
	if grace > 0 or (current_state == State.STALK and withdrawing):
		tint.a = 0.65
	draw_set_transform(Vector2.ZERO, 0, Vector2(-facing, 1))
	draw_texture(tex, Vector2(-27 if pose == 2 else -floorf(tex.get_width()/2.0), 14 - tex.get_height() + bounce), tint)
	if pose == 1:
		var warning := Color("ffce52" if state_ticks % 8 < 4 else "ff5941")
		for x in [31, 39]:
			draw_polyline(PackedVector2Array([Vector2(-x, -9),Vector2(-x-4,-5),Vector2(-x,-1)]), warning, 2)
	if current_state == State.DEBRIS_VOLLEY:
		draw_circle(Vector2(-22,-8), 2 + state_ticks % 5, Color("ff8e47"))
		draw_circle(Vector2(-22,-8), 2, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
