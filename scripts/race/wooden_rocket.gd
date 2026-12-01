class_name WoodenRocket
extends Node3D
## A clumsy homemade wooden rocket (Meshy model, ADR 0025) that flies past the
## Sidereal Circuit now and then: from a random spot near the deck, across it,
## wobbling and puffing smoke. Decoration only: nothing hits it.

const MODEL := "res://assets/models/space/wooden_rocket.glb"
## Height of the model; it is longer than tall, flying with its nose to -X
## (the fins are at +X).
const HEIGHT := 6.0
const SPEED := 55.0
## Seconds between two passes.
const WAIT_MIN := 8.0
const WAIT_MAX := 20.0

var course: CourseTrack

var _body := MeshInstance3D.new()
var _smoke := CPUParticles3D.new()
var _rng := RandomNumberGenerator.new()
var _from := Vector3.ZERO
var _dir := Vector3.FORWARD
var _travel := 0.0
var _time := 0.0
var _wait := 0.0


func _ready() -> void:
	_rng.randomize()
	_body.mesh = ModelKit.textured(MODEL, HEIGHT)
	# Centered on the node.
	_body.position = Vector3(0, -HEIGHT * 0.5, 0)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	_smoke.amount = 40
	_smoke.lifetime = 1.4
	_smoke.local_coords = false
	# Out of the back (+X), behind the fins.
	_smoke.position = Vector3(_body.mesh.get_aabb().end.x, 0, 0)
	_smoke.direction = Vector3.RIGHT
	_smoke.spread = 25.0
	_smoke.initial_velocity_min = 2.0
	_smoke.initial_velocity_max = 5.0
	_smoke.gravity = Vector3.ZERO
	_smoke.scale_amount_min = 1.2
	_smoke.scale_amount_max = 2.6
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.75, 0.72, 0.8, 0.6)
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = grey
	_smoke.mesh = puff
	add_child(_smoke)
	visible = false
	_smoke.emitting = false
	_wait = _rng.randf_range(3.0, 8.0)


func _process(delta: float) -> void:
	if course == null:
		return
	if not visible:
		_wait -= delta
		if _wait <= 0.0:
			_start()
		return
	_time += delta
	var along := _time * SPEED
	if along > _travel:
		visible = false
		_smoke.emitting = false
		_wait = _rng.randf_range(WAIT_MIN, WAIT_MAX)
		return
	# A bumpy, wobbly ride: it is made of planks.
	var bob := Vector3(0, sin(_time * 3.1) * 1.5, 0)
	position = _from + _dir * along + bob
	# Nose (-X) along the way, pitching with the bumps and rocking side to side.
	var nose := (_dir + Vector3(0, cos(_time * 3.1) * 0.08, 0)).normalized()
	var back := -nose
	var up := Vector3.UP - back * Vector3.UP.dot(back)
	up = up.normalized()
	basis = Basis(back, up, back.cross(up)) * Basis(Vector3.RIGHT, sin(_time * 7.0) * 0.15)


## A new pass: across the deck at a random spot, a little to one side and above.
func _start() -> void:
	var d := _rng.randf_range(0.0, course.length)
	var i := course.index_at(d)
	var p := course.edge(i, _rng.randf_range(25.0, 60.0) * (1.0 if _rng.randf() < 0.5 else -1.0))
	var near := Vector3(p.x, course.ground_height_at(d, 0.0) + _rng.randf_range(12.0, 35.0), p.y)
	var angle := _rng.randf() * TAU
	_dir = Vector3(cos(angle), _rng.randf_range(-0.15, 0.25), sin(angle)).normalized()
	_travel = SPEED * 7.0
	_from = near - _dir * _travel * 0.5
	_time = 0.0
	position = _from
	visible = true
	_smoke.emitting = true
