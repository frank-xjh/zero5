class_name FeelTuning
extends RefCounted

const PHYSICS_FPS := 60.0

# Movement values stay in pixels/second; timing windows stay in integer ticks.
const RUN_SPEED := 120.0
const RUN_START_SPEED := 30.0
const RUN_START_TICKS := 5
const GRAVITY := 900.0
const MAX_FALL_SPEED := 420.0
const JUMP_VELOCITY := -300.0
const COYOTE_TICKS := 0
const JUMP_BUFFER_TICKS := 0

const DASH_SPEED := 210.0
const DASH_TICKS := 29
const DASH_COOLDOWN_TICKS := 0 # Original ground input accepts a fresh Dash edge immediately.
const DASH_END_SPEED := 0.0
const DASH_AFTERIMAGE_SAMPLE_TICKS := 3
const DASH_AFTERIMAGE_LIFETIME_TICKS := 10
const DASH_AFTERIMAGE_LIMIT := 3

const WALL_SLIDE_SPEED := 90.0
const WALL_JUMP_X := 120.0
const WALL_JUMP_Y := -285.0
const WALL_REGRAB_LOCK_TICKS := 7

const MAX_HP := 16
const HURT_TICKS := 16
const INVULNERABLE_TICKS := 90
const HURT_KNOCKBACK_X := 60.0
const HURT_KNOCKBACK_Y := 0.0

# Saber reach/height only size the procedural art fallback. Runtime collision
# comes from RmzSaberHitboxLibrary's original per-command rectangles.
const SABER_ATTACKS := [
	{"startup": 3, "active": 4, "recovery": 11, "damage": 2, "reach": 20.0, "height": 14.0, "hitstop": 3},
	{"startup": 2, "active": 4, "recovery": 18, "damage": 2, "reach": 22.0, "height": 16.0, "hitstop": 4},
	{"startup": 4, "active": 5, "recovery": 25, "damage": 3, "reach": 25.0, "height": 20.0, "hitstop": 4},
]
const SABER_WALK_OPENING_TICKS := 2
const SABER_WALK_ATTACK := {"startup": 0, "active": 6, "recovery": 10, "damage": 2, "reach": 20.0, "height": 14.0, "hitstop": 3}
const COMBO_BUFFER_TICKS := 9
const SABER_CHARGE_TICKS := 40
const SABER_FULL_CHARGE_TICKS := 120
const CHARGE_SLASH := {"startup": 4, "active": 7, "recovery": 14, "damage": 5, "reach": 31.0, "height": 24.0, "hitstop": 5}
const SABER_AIR_OPEN_TICKS := 10
const SABER_AIR_END_TICKS := 8

const BUSTER_CHARGE_TICKS := 40
const BUSTER_FULL_CHARGE_TICKS := 120
const BUSTER_CHARGE_FORM_TICKS := 8
const BUSTER_NORMAL_SPEED := 285.0
const BUSTER_SEMI_SPEED := 360.0
const BUSTER_FULL_SPEED := 420.0
const BUSTER_SPEED := BUSTER_NORMAL_SPEED
const BUSTER_COOLDOWN_TICKS := 10
const BUSTER_BUFFER_TICKS := 3
const BUSTER_WALL_VISUAL_TICKS := 12
const BUSTER_NORMAL_DAMAGE := 2
const BUSTER_DASH_DAMAGE := 3
const BUSTER_SEMI_DAMAGE := 6
const BUSTER_FULL_DAMAGE := 12
const BUSTER_DAMAGE := BUSTER_NORMAL_DAMAGE
const MAX_BUSTER_SHOTS := 3
const BUSTER_MUZZLE_SOURCE_OFFSETS := {
	"ladder": Vector2(27.0, -17.0),
	"idle": Vector2(30.0, -21.0),
	"run": Vector2(32.0, -18.0),
	"dash": Vector2(36.0, -16.0),
	"air": Vector2(30.0, -22.0),
	"wall": Vector2(27.0, -18.0),
}

static func hitstop_for(label: String) -> int:
	if label.begins_with("charge-"):
		return int(CHARGE_SLASH.hitstop)
	if label == "saber-walk":
		return int(SABER_WALK_ATTACK.hitstop)
	var index := label.trim_prefix("saber-").to_int() - 1
	if label.begins_with("saber-") and index >= 0 and index < SABER_ATTACKS.size():
		return int(SABER_ATTACKS[index].hitstop)
	return 4

static func jump_apex_pixels() -> float:
	# The original movement order applies gravity after position, adding half a velocity step.
	return (JUMP_VELOCITY * JUMP_VELOCITY) / (2.0 * GRAVITY) + absf(JUMP_VELOCITY) / (2.0 * PHYSICS_FPS)

static func dash_distance_pixels() -> float:
	return DASH_SPEED * float(DASH_TICKS) / PHYSICS_FPS
