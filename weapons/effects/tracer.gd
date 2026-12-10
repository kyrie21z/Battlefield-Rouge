class_name Tracer
extends MeshInstance3D
## Volumetric shader-driven ballistic streak that flies from muzzle to impact
## and frees itself. Uses a cached 3-fin crossed mesh with vfx_weapon_ballistic
## (HDR incandescent core, axial plasma flow, noise-dissolving tail, electric
## filaments). Zero physics, zero global RNG consumption (ADR 0005).

const SPEED := 190.0
const LENGTH := 6.8
const THICKNESS := 0.108
## Longest path drawn, so a shot into the sky does not chase the horizon.
const MAX_PATH := 120.0
## The player's default tracer colour; realm tints come from Projectile.REALM_TINTS.
const DEFAULT_TINT := Color(1.0, 0.86, 0.55, 0.92)

var _from := Vector3.ZERO
var _direction := Vector3.FORWARD
var _distance := 0.0
var _travelled := 0.0
var _width_scale := 1.0


static func spawn(parent: Node, from: Vector3, to: Vector3,
		tint: Color = DEFAULT_TINT) -> Tracer:
	var path := to - from
	if path.length() < 0.5:
		return null
	var tracer := Tracer.new()
	tracer._from = from
	tracer._direction = path.normalized()
	tracer._distance = minf(path.length(), MAX_PATH)
	tracer._width_scale = float(WeaponVFXStyle.params()["tracer_width_scale"])
	tracer.mesh = WeaponVFXStyle.cross_streak_mesh()
	tracer.material_override = WeaponVFXStyle.make_ballistic_material(
		tint, -1.0, 0.0, 1.0, 0.74, "tracer"
	)
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tracer)
	tracer._place()
	return tracer


func _process(delta: float) -> void:
	_travelled += SPEED * delta
	if _travelled - LENGTH >= _distance:
		queue_free()
		return
	_place()


## Streak between the tail and the head of the flight, along the shot line.
func _place() -> void:
	var head := minf(_travelled, _distance)
	var tail := maxf(_travelled - LENGTH, 0.0)
	var length := maxf(head - tail, 0.01)
	var up := Vector3.UP if absf(_direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(_direction, up)
	var w := THICKNESS * _width_scale
	basis.x *= w
	basis.y *= w
	# Stretch the local flight axis. World-axis scaling after rotation skews
	# the streak away from its path when the player turns or pitches the gun.
	basis.z *= length
	global_transform = Transform3D(basis, _from + _direction * (head + tail) * 0.5)
