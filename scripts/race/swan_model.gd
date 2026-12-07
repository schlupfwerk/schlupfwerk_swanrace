class_name SwanModel
extends Node3D
## Cartoon swan with a bit of ostrich, built from a few smooth primitives.
## Origin on the ground between the feet, facing -Z.
## Visual only: nothing here affects movement or collisions.

## A foot touched the ground while running. `strength` is 0..1 (speed),
## `foot` is -1 (left) or 1 (right).
signal stepped(strength: float, foot: int)

enum Face { HAPPY, ANGRY, LAUGH, CRY, SURPRISED, DIZZY }

const FEATHER_SHADER := preload("res://shaders/feather.gdshader")
const LENS_SHADER := preload("res://shaders/lens.gdshader")
const CAPE_SHADER := preload("res://shaders/cape.gdshader")
const LEG_SHADER := preload("res://shaders/leg.gdshader")

const BODY_HEIGHT := 1.15
const HEAD_SCALE := 1.15
const WING_OPEN_ANGLE := 1.35
const BEAK_COLOR := Color("ff9a1f")
## Thin soft outline around the whole swan (inverted hull, drawn as a second
## pass of every opaque material). Not in lite mode: it doubles the draw calls.
const OUTLINE_WIDTH := 0.008
## Lite mode: parts smaller than this (eyes, lashes, feathers, buttons...) are
## not drawn farther than LITE_SMALL_RANGE from the camera.
const LITE_SMALL_PART := 0.3
const LITE_SMALL_RANGE := 18.0
## The pets in the bags (Meshy models with their textures, ADR 0025).
const PUPPY_MODEL := "res://assets/models/animals/puppy_head.glb"
const KITTEN_MODEL := "res://assets/models/animals/kitten_head.glb"
const PET_HEIGHT := 0.5
const DARK := Color("151518")
const WOOD := Color("8a6440")
## Eye shape per expression: eye height, pupil size.
const EXPRESSIONS := {
	Face.HAPPY: [0.85, 1.0],
	Face.ANGRY: [0.7, 0.9],
	Face.LAUGH: [0.16, 1.0],
	Face.CRY: [0.8, 1.05],
	Face.SURPRISED: [1.15, 0.65],
	Face.DIZZY: [0.95, 1.0],
}
## Eyes sit low on the head, well under any hat, so the lashes show.
const EYE_Y := -0.02
## Packs on the back (not the cape) sit this far from where they were drawn:
## forward and up, close to the neck instead of on the tail.
const PACK_SHIFT := Vector3(0, 0.08, -0.22)
## Hats sit this much higher than they used to (caps and beanies come down
## over the forehead; brimmed hats rest on top of the head).
const HAT_LIFT := 0.09
const BRIM_LIFT := 0.02
## Round parts get this many more segments with high scenery detail (the PC
## default): smoother silhouettes, since the swans are always seen up close.
const SMOOTH_SEGMENTS := 1.6

static var _outline: StandardMaterial3D

## True while wading in the sea: splashes at the feet.
var wet := false
## 0..1 while drowning: flailing wings, head up, bubbles.
var drowning := 0.0
## True while the turbo is pushing: speed streaks behind the swan.
var boosting := false
## True while gliding down from a jump: wings wide open.
var gliding := false
## True on skis (snow courses): skis under the feet, no strides, a tuck.
var skiing := false
## 0..1 how hard the swan is working (steep climbs): drops of sweat fly off.
var effort := 0.0
## Face shown with the eyes and brows.
var expression := Face.HAPPY

var _feather_mat := ShaderMaterial.new()
var _leg_mat := ShaderMaterial.new()
var _lens_mat := ShaderMaterial.new()
var _body_pivot := Node3D.new()
var _neck := Node3D.new()
## The head turns around where it joins the neck (_head_joint); _head, its
## child, is the middle of the skull, where the eyes and hats are placed.
var _head_joint := Node3D.new()
var _head := Node3D.new()
var _wing_l := Node3D.new()
var _wing_r := Node3D.new()
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _bare_feet: Array[MeshInstance3D] = []
var _meshes: Array[MeshInstance3D] = []
## Item id -> meshes that show it.
var _item_meshes := {}
## Item id -> material that takes the chosen color.
var _item_mats := {}
## Outfit id -> fabric material (moves with the swan).
var _cloth_mats := {}
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _tears: CPUParticles3D
var _blink := 0.0
var _next_blink := 3.0
var _smoke: CPUParticles3D
var _wind: Array[CPUParticles3D] = []
var _land_dust: CPUParticles3D
var _splash: CPUParticles3D
var _boost: CPUParticles3D
var _sweat: CPUParticles3D
var _phase := 0.0
var _wing_open := 0.0
## Landing squash and take-off stretch, 1 right after the event, fading to 0.
var _squash := 0.0
var _stretch := 0.0
## Dazed after bumping into something: 1 right after the bump, fading to 0.
var _daze := 0.0
var _daze_stars := Node3D.new()
## Smoothed steering, for leaning and looking into turns.
var _turn_look := 0.0
## Head toss when honking: 1 right after, fading to 0.
var _honk := 0.0
## Dancing lightly on the podium: sways, bobs the head, taps the feet.
var dancing := false
var _dance_offset := randf() * TAU
## Celebrating on the podium (last place): see celebrate().
var _celebrating := false
var _jaw := Node3D.new()
## The sock's foot: hidden inside closed footwear, or it pokes through.
var _sock_feet: Array[MeshInstance3D] = []
## Everything on the back hangs from here and swings with the stride.
var _back := Node3D.new()
## One ski under each foot (children of the knees), shown while skiing.
var _skis: Array[Node3D] = []


func _init() -> void:
	_feather_mat.shader = FEATHER_SHADER
	_lens_mat.shader = LENS_SHADER
	_leg_mat.shader = LEG_SHADER
	_build_body()
	_build_head()
	_build_wings()
	_build_legs()
	_build_skis()
	_build_head_items()
	_build_glasses()
	_build_face_items()
	_build_footwear()
	_build_back_items()
	_build_effects()
	if Settings.lite():
		_hide_small_parts_far()
	apply_look(SwanLook.new())


func apply_look(look: SwanLook) -> void:
	_feather_mat.set_shader_parameter("color_bottom", look.feather_color)
	_feather_mat.set_shader_parameter("color_top", look.feather_color_2)
	_feather_mat.set_shader_parameter(
			"use_gradient", look.feather_style == SwanLook.FeatherStyle.GRADIENT)
	_leg_mat.set_shader_parameter("color", look.leg_color)
	for id: String in _item_meshes:
		if id.begins_with("glasses_"):
			continue
		var worn := look.is_wearing(id)
		for mesh: MeshInstance3D in _item_meshes[id]:
			mesh.visible = worn
		if worn and id != "lashes":
			(_item_mats[id] as StandardMaterial3D).albedo_color = look.accessories[id]
			if _cloth_mats.has(id):
				(_cloth_mats[id] as ShaderMaterial).set_shader_parameter("color", look.accessories[id])
	# Glasses: shape, frame color and lens (solid or gradient).
	for style: String in SwanLook.GLASSES_STYLES:
		for mesh: MeshInstance3D in _item_meshes["glasses_" + style]:
			mesh.visible = look.glasses_style == style
	(_item_mats["glasses"] as StandardMaterial3D).albedo_color = look.glasses_frame
	_lens_mat.set_shader_parameter("color_top", look.glasses_lens)
	_lens_mat.set_shader_parameter("color_bottom",
			look.glasses_lens_2 if look.glasses_lens_gradient else look.glasses_lens)
	# Closed footwear hides the bare feet; the Japanese sandals show them.
	var footwear := look.footwear()
	var socks := look.is_wearing("socks")
	var open_feet := footwear == "" or footwear == "flip_flops"
	for foot in _bare_feet:
		foot.visible = open_feet and not socks
	for foot in _sock_feet:
		foot.visible = open_feet and socks


## 0 = invisible, 1 = solid. Used to blink back in after drowning.
func set_fade(alpha: float) -> void:
	for mesh in _meshes:
		mesh.transparency = 1.0 - clampf(alpha, 0.0, 1.0)


## Called every frame with the swan's current state.
## `brake` is 0..1: the wings open as much as the brake is pressed.
func animate(delta: float, speed_ratio: float, steer: float, accel: float,
		brake: float, on_ground: bool) -> void:
	var braking := brake > 0.05
	# On skis the legs don't stride: the swan glides, so nothing waddles.
	var moving := 0.0 if skiing else clampf(speed_ratio * 2.0, 0.0, 1.0)
	var smooth := 1.0 - exp(-10.0 * delta)
	var legs := 1.0 - exp(-25.0 * delta)
	for ski in _skis:
		ski.visible = skiing
	if on_ground and skiing:
		# Standing on the skis, feet a little apart; tucking lowers the body.
		for side in 2:
			_hips[side].rotation.x = lerpf(_hips[side].rotation.x, 0.04, legs)
			_knees[side].rotation.x = lerpf(_knees[side].rotation.x, -0.12, legs)
		_hips[0].rotation.z = -0.1
		_hips[1].rotation.z = 0.1
		_body_pivot.position.y = lerpf(_body_pivot.position.y, BODY_HEIGHT - 0.1 * accel, smooth)
	elif on_ground:
		var previous_phase := _phase
		# Long, bouncy strides: few steps per second, big swing.
		_phase += (3.2 + 5.5 * speed_ratio) * delta * moving
		# One step every half stride, alternating feet.
		if moving > 0.1 and floori(_phase / PI) != floori(previous_phase / PI):
			stepped.emit(moving, -1 if floori(_phase / PI) % 2 == 0 else 1)
		for side in 2:
			var phase := _phase + PI * side
			var swing := sin(phase) * 1.1 * moving
			# The knee folds while the leg swings forward, and a little at rest.
			var fold := 0.12 + maxf(cos(phase), 0.0) * 1.1 * moving
			_hips[side].rotation.x = lerpf(_hips[side].rotation.x, swing + fold * 0.35, legs)
			_knees[side].rotation.x = lerpf(_knees[side].rotation.x, -fold, legs)
		# Gangly: knees flick out a little on every stride.
		_hips[0].rotation.z = -0.07 - maxf(sin(_phase), 0.0) * 0.12 * moving
		_hips[1].rotation.z = 0.07 + maxf(-sin(_phase), 0.0) * 0.12 * moving
		var bob := absf(sin(_phase)) * 0.12 * moving
		var breathe := sin(Time.get_ticks_msec() * 0.003) * 0.015 * (1.0 - moving)
		_body_pivot.position.y = BODY_HEIGHT + bob + breathe - 0.05 * moving
	else:
		# Tuck the legs back while in the air.
		for side in 2:
			_hips[side].rotation.x = lerpf(_hips[side].rotation.x, -0.5 - 0.2 * side, legs)
			_knees[side].rotation.x = lerpf(_knees[side].rotation.x, -1.3, legs)
		_body_pivot.position.y = lerpf(_body_pivot.position.y, BODY_HEIGHT, smooth)

	# Clumsy waddle: the body rolls and twists with each stride.
	var lean := -0.25 * accel * moving + (0.15 if braking else 0.0)
	if skiing:
		# The tuck: body forward and low (accelerate).
		lean = -0.4 * accel + (0.15 if braking else 0.0)
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, lean, 1.0 - exp(-8.0 * delta))
	_body_pivot.rotation.z = sin(_phase) * 0.13 * moving
	# Turning: the body twists and leans into the curve.
	_turn_look = lerpf(_turn_look, steer, 1.0 - exp(-6.0 * delta))
	_body_pivot.rotation.y = sin(_phase + 0.6) * 0.09 * moving - _turn_look * 0.22
	var carve := 0.45 if skiing else maxf(moving, 0.3)
	rotation.z = lerpf(rotation.z, -steer * 0.24 * carve, 1.0 - exp(-8.0 * delta))

	# The faster it runs, the lower the head goes, bobbing forward and back.
	var neck_lean := -0.8 * speed_ratio - 0.1 * accel + sin(_phase * 2.0 + 0.8) * 0.14 * moving
	neck_lean = lerpf(neck_lean, 0.45, drowning)
	_neck.rotation.x = lerpf(_neck.rotation.x, neck_lean, smooth)
	# The head looks into the turn (and shakes when dazed).
	_daze = move_toward(_daze, 0.0, delta / Swan.STUN_TIME)
	_neck.rotation.y = -_turn_look * 0.45 + sin(Time.get_ticks_msec() * 0.03) * 0.55 * _daze
	_neck.rotation.z = -_turn_look * 0.2 + sin(Time.get_ticks_msec() * 0.021) * 0.25 * _daze
	_honk = move_toward(_honk, 0.0, delta * 2.5)
	_head_joint.rotation.x = -(_neck.rotation.x + _body_pivot.rotation.x) * 0.75 + 0.5 * drowning
	_head_joint.rotation.x -= sin(_honk * PI) * 0.5
	_daze_stars.visible = _daze > 0.05
	_daze_stars.rotation.y += delta * 6.0
	_animate_face(delta)

	# Braking opens the wings; running sweeps them back, flapping a little.
	# Drowning: frantic flapping. Gliding down from a jump: wide open.
	_wing_open = move_toward(_wing_open, clampf(brake, 0.0, 1.0), delta * 7.0)
	var run_open := (0.45 + sin(_phase * 2.0) * 0.12) * speed_ratio
	var flail := (0.9 + sin(Time.get_ticks_msec() * 0.03) * 0.6) * drowning
	var glide_open := (1.25 + sin(Time.get_ticks_msec() * 0.012) * 0.12) if gliding else 0.0
	var open := maxf(maxf(maxf(ease(_wing_open, -2.0) * WING_OPEN_ANGLE, run_open), flail), glide_open)
	var sweep := 0.0 if gliding else 0.45 * speed_ratio * (1.0 - _wing_open) * (1.0 - drowning)
	_wing_l.rotation = Vector3(0.0, -sweep, -open)
	_wing_r.rotation = Vector3(0.0, sweep, open)

	# Things on the back swing and bounce with each stride.
	_back.rotation.z = sin(_phase + 0.9) * 0.16 * moving
	_back.rotation.x = absf(sin(_phase + 0.5)) * 0.12 * moving - 0.04 * moving
	_back.position.y = 0.45 + absf(cos(_phase)) * 0.04 * moving
	# The cape trails behind with speed and bounces with the stride.
	var sway := clampf(speed_ratio * 0.9 + absf(sin(_phase)) * 0.25 * moving, 0.0, 1.3)
	for mat: ShaderMaterial in _cloth_mats.values():
		mat.set_shader_parameter("sway", sway)

	_splash.emitting = (wet and moving > 0.15) or drowning > 0.1
	_boost.emitting = boosting
	_sweat.emitting = effort > 0.35 and on_ground
	_smoke.emitting = on_ground and not wet and accel > 0.2 and speed_ratio > 0.05
	for wind in _wind:
		wind.emitting = braking and _wing_open > 0.3
	# Squash on landing, stretch on take-off.
	_squash = move_toward(_squash, 0.0, delta * 4.0)
	_stretch = move_toward(_stretch, 0.0, delta * 3.0)
	var squash := _squash * _squash
	var stretch := sin(_stretch * PI)
	_body_pivot.scale = Vector3(1.0 + 0.16 * squash - 0.06 * stretch,
			1.0 - 0.24 * squash + 0.12 * stretch, 1.0 + 0.16 * squash - 0.06 * stretch)
	_body_pivot.position.y -= 0.14 * squash
	for side in _skis.size():
		_skis[side].rotation = Vector3(-(_hips[side].rotation.x + _knees[side].rotation.x), 0.0,
				-_hips[side].rotation.z)
	_feather_mat.set_shader_parameter("root_y", global_position.y)
	if dancing:
		_dance_pose()
	if _celebrating:
		_celebrate_pose()


## Eyes and pupils follow the expression; the swan blinks now and then.
func _animate_face(delta: float) -> void:
	var shape: Array = EXPRESSIONS[expression]
	var blend := 1.0 - exp(-12.0 * delta)
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 1.0
		_next_blink = randf_range(2.5, 5.0)
	_blink = move_toward(_blink, 0.0, delta * 8.0)
	var eye_height: float = shape[0] * (1.0 - 0.85 * sin(_blink * PI))
	for side in 2:
		var side_sign := -1.0 if side == 0 else 1.0
		var eye := _eyes[side]
		eye.scale.y = lerpf(eye.scale.y, eye_height, blend)
		var pupil := _pupils[side]
		pupil.scale = pupil.scale.lerp(Vector3.ONE * shape[1], blend)
		if expression == Face.DIZZY:
			var t := Time.get_ticks_msec() * 0.012 + side * PI
			pupil.position = Vector3(0.025 * side_sign, 0.01, -0.045) + Vector3(cos(t), sin(t), 0) * 0.018
		else:
			pupil.position = pupil.position.lerp(Vector3(0.025 * side_sign, 0.01, -0.045), blend)
	if _celebrating:
		# Wink: the left eye shut tight, the right one wide open.
		_eyes[0].scale.y = 0.1
		_eyes[1].scale.y = 1.05
	_tears.emitting = expression == Face.CRY


## Called when the swan touches the ground after a jump.
func land(strength: float) -> void:
	_squash = clampf(strength, 0.4, 1.0)
	_land_dust.amount = 10 + int(14 * _squash)
	_land_dust.restart()


## Called when the swan jumps.
func take_off() -> void:
	_stretch = 1.0


## Called when the swan bumps into something: head shake and little stars.
func daze() -> void:
	_daze = 1.0


# --- Body -----------------------------------------------------------------

func _build_body() -> void:
	_body_pivot.position.y = BODY_HEIGHT
	add_child(_body_pivot)
	var parts := SwanMesh.parts(HEAD_SCALE)
	# Body and tail, one Meshy model cut in parts (SwanMesh).
	_add(_body_pivot, parts.body, Vector3.ZERO, Vector3.ONE, _feather_mat)
	# S-shaped neck on its own pivot, so the head can lower when running.
	_neck.position = parts.neck_at
	_body_pivot.add_child(_neck)
	_add(_neck, parts.neck, Vector3.ZERO, Vector3.ONE, _feather_mat)


func _build_head() -> void:
	var parts := SwanMesh.parts(HEAD_SCALE)
	_head_joint.position = parts.head_joint_at
	_neck.add_child(_head_joint)
	_head.position = parts.head_at
	_head.scale = Vector3.ONE * HEAD_SCALE
	_head_joint.add_child(_head)
	# A long head tapering into the beak.
	_add(_head, parts.head, Vector3.ZERO, Vector3.ONE, _feather_mat)
	_add(_head, parts.beak, Vector3.ZERO, Vector3.ONE, _toon(BEAK_COLOR))
	# Big cartoon eyes, low on the head: each eye squashes for expressions and blinks.
	var white := _toon(Color.WHITE)
	var black := _toon(DARK)
	for side in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(0.12 * side, EYE_Y, -0.12)
		_head.add_child(eye)
		_eyes.append(eye)
		_sphere(eye, 0.078, Vector3.ONE, Vector3.ZERO, white)
		var pupil := Node3D.new()
		pupil.position = Vector3(0.025 * side, 0.01, -0.045)
		eye.add_child(pupil)
		_pupils.append(pupil)
		_sphere(pupil, 0.042, Vector3.ONE, Vector3.ZERO, black)
		_sphere(pupil, 0.012, Vector3.ONE, Vector3(-0.012, 0.015, -0.03), white, Vector3.ZERO, 6, 4)
	# Tears for the crying face.
	_tears = CPUParticles3D.new()
	_tears.emitting = false
	_tears.amount = 8
	_tears.lifetime = 0.8
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.06
	drop.radial_segments = 6
	drop.rings = 3
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.6, 0.85, 1.0, 0.9)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = drop_mat
	_tears.mesh = drop
	_tears.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_tears.emission_points = PackedVector3Array([Vector3(-0.17, EYE_Y - 0.045, -0.15),
			Vector3(0.17, EYE_Y - 0.045, -0.15)])
	_tears.direction = Vector3(0, -1, -0.2)
	_tears.spread = 15.0
	_tears.initial_velocity_min = 0.4
	_tears.initial_velocity_max = 0.8
	_tears.gravity = Vector3(0, -4.0, 0)
	_head.add_child(_tears)
	# Little stars that spin around the head when dazed.
	_daze_stars.position = Vector3(0, 0.38, 0)
	_daze_stars.visible = false
	_head.add_child(_daze_stars)
	var star_mat := _toon(Color("ffd23f"))
	star_mat.emission_enabled = true
	star_mat.emission = Color("ffd23f")
	star_mat.emission_energy_multiplier = 0.6
	for k in 3:
		var a := TAU * k / 3.0
		_sphere(_daze_stars, 0.06, Vector3.ONE, Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3), star_mat,
				Vector3.ZERO, 6, 4)


func _build_wings() -> void:
	for side in [-1.0, 1.0]:
		var pivot := _wing_l if side < 0 else _wing_r
		var parts := SwanMesh.parts(HEAD_SCALE)
		var at: Vector3 = parts.wing_at
		pivot.position = Vector3(at.x * side, at.y, at.z)
		_body_pivot.add_child(pivot)
		_add(pivot, parts["wing_l" if side < 0 else "wing_r"], Vector3.ZERO, Vector3.ONE,
				_feather_mat)


## Legs with a knee: hip pivot -> thigh -> knee pivot -> shin -> foot.
## Relative to the knee, the ground is at y = -0.43.
func _build_legs() -> void:
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(0.3 * side, 0.85, 0.05)
		add_child(hip)
		_hips.append(hip)
		# Fluffy thigh, like an ostrich.
		_sphere(hip, 0.13, Vector3(1.0, 1.3, 1.0), Vector3(0, 0.02, 0), _feather_mat)
		_capsule(hip, 0.05, 0.47, Vector3(0, -0.2, 0), _leg_mat)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.42, 0)
		hip.add_child(knee)
		_knees.append(knee)
		_sphere(knee, 0.055, Vector3.ONE, Vector3.ZERO, _leg_mat, Vector3.ZERO, 8, 5)
		_capsule(knee, 0.045, 0.46, Vector3(0, -0.2, 0), _leg_mat)
		# Two toes, like an ostrich: a big inner toe and a small outer one.
		var toe_big := _sphere(knee, 0.5, Vector3(0.09, 0.05, 0.26),
				Vector3(-0.03 * side, -0.405, -0.12), _leg_mat, Vector3(0, 0.12 * side, 0), 10, 5)
		var toe_small := _sphere(knee, 0.5, Vector3(0.065, 0.04, 0.17),
				Vector3(0.06 * side, -0.41, -0.08), _leg_mat, Vector3(0, -0.3 * side, 0), 10, 5)
		var heel := _sphere(knee, 0.05, Vector3(1.0, 0.7, 1.0), Vector3(0, -0.4, 0.02), _leg_mat,
				Vector3.ZERO, 8, 4)
		_bare_feet.append_array([toe_big, toe_small, heel])


## Skis: long, thin, tips curved up, under each foot. Children of the knees
## (the foot is there), turned every frame so they stay flat (animate).
func _build_skis() -> void:
	var mat := _toon(Color("d8342c"))
	_add_outline(mat)
	for knee in _knees:
		var ski := Node3D.new()
		ski.position = Vector3(0, -0.44, -0.05)
		ski.visible = false
		knee.add_child(ski)
		_skis.append(ski)
		var board := BoxMesh.new()
		board.size = Vector3(0.13, 0.03, 1.6)
		var body := MeshInstance3D.new()
		body.mesh = board
		body.material_override = mat
		ski.add_child(body)
		var tip_mesh := BoxMesh.new()
		tip_mesh.size = Vector3(0.13, 0.03, 0.25)
		var tip := MeshInstance3D.new()
		tip.mesh = tip_mesh
		tip.material_override = mat
		tip.position = Vector3(0, 0.05, -0.88)
		tip.rotation.x = 0.45
		ski.add_child(tip)


# --- Things to wear -----------------------------------------------------------

func _item(id: String) -> StandardMaterial3D:
	if not _item_mats.has(id):
		_item_mats[id] = _toon(Color.WHITE)
		_item_meshes[id] = []
		_add_outline(_item_mats[id])
	return _item_mats[id]


func _wear(id: String, mesh: MeshInstance3D) -> MeshInstance3D:
	if not _item_meshes.has(id):
		_item_meshes[id] = []
	mesh.visible = false
	_item_meshes[id].append(mesh)
	return mesh


func _build_head_items() -> void:
	# Hats sit on their own pivot, a little above the head, clear of the eyes.
	var hats := Node3D.new()
	hats.position.y = HAT_LIFT
	_head.add_child(hats)
	var brimmed := Node3D.new()
	brimmed.position.y = BRIM_LIFT
	_head.add_child(brimmed)
	# Meshy models (AccessoryMesh): size in meters and where the middle of
	# their bottom goes.
	_hat(hats, "cap", Vector3(0.5, 0, 0), Vector3(0, 0.0, -0.05))
	_hat(brimmed, "straw_hat", Vector3(0.9, 0, 0), Vector3(0, 0.07, 0))
	_hat(brimmed, "top_hat", Vector3(0.6, 0, 0), Vector3(0, 0.09, 0))
	_hat(brimmed, "cowboy_hat", Vector3(0.8, 0, 0), Vector3(0, 0.07, 0))
	_hat(hats, "beanie", Vector3(0.52, 0, 0), Vector3(0, -0.03, 0.01))
	_hat(_head, "wig", Vector3(0.56, 0, 0), Vector3(0, -0.1, 0.07))
	_hat(_head, "wig_long", Vector3(0.52, 0.8, 0), Vector3(0, -0.5, 0.1))


func _hat(parent: Node3D, id: String, size: Vector3, at: Vector3) -> void:
	_wear(id, _add(parent, AccessoryMesh.get_mesh(id, size).main, at, Vector3.ONE, _item(id)))


func _build_glasses() -> void:
	# Perched halfway down the beak: the front of the frame here, the arms back
	# along the head.
	var at := Vector3(0, 0.03, -0.38)
	var frame := _item("glasses")
	for style: String in SwanLook.GLASSES_STYLES:
		var id := "glasses_" + style
		_item_meshes[id] = []
		var meshes: Dictionary = AccessoryMesh.get_mesh(id, Vector3(0.46, 0, 0), Vector3(0.5, 0.5, 0.0))
		_wear(id, _add(_head, meshes.main, at, Vector3.ONE, frame))
		if meshes.has("lens"):
			_wear(id, _add(_head, meshes.lens, at, Vector3.ONE, _lens_mat))


func _build_face_items() -> void:
	# Lipstick: only the tip of the beak.
	var lipstick := _item("lipstick")
	lipstick.roughness = 0.2
	var parts := SwanMesh.parts(HEAD_SCALE)
	var tip: Vector3 = parts.beak_tip
	_wear("lipstick", _add(_head, _cylinder(0.05, 0.019, 0.13, 12), tip + Vector3(0, 0, 0.05),
			Vector3.ONE, lipstick, Vector3(-PI / 2, 0, 0)))
	# Lashes: a fan over the outer corner of each eye, leaning out (beside the
	# eye, not on top of it).
	var black := _toon(DARK)
	var lashes: ArrayMesh = AccessoryMesh.get_mesh("lashes", Vector3(0.15, 0, 0)).main
	for side in [-1.0, 1.0]:
		var eye := Vector3(0.12 * side, EYE_Y, -0.12)
		_wear("lashes", _add(_head, lashes, eye + Vector3(0.05 * side, 0.06, -0.03), Vector3.ONE,
				black, Vector3(-0.3, PI - 0.64 * side, 0.5 * side)))
	# Necklaces sit high on the neck, well above any collar or hood, tipping
	# forward a little.
	var center: Vector3 = parts.collar_center
	var radius: float = parts.collar_radius
	var tilt_angle: float = parts.collar_tilt
	var tilt := Basis(Vector3.RIGHT, tilt_angle)
	var front := center + tilt * Vector3(0, 0, -radius)
	var round := _item("necklace_round")
	round.metallic = 0.6
	_wear("necklace_round", _add(_neck, _torus(radius - 0.013, radius + 0.013), center, Vector3.ONE,
			round, Vector3(tilt_angle, 0, 0)))
	var vee := _item("necklace")
	vee.metallic = 0.6
	_wear("necklace", _add(_neck, _torus(radius - 0.01, radius + 0.01), center, Vector3.ONE,
			vee, Vector3(tilt_angle, 0, 0)))
	var pendant := Vector3(0, front.y - 0.08, SwanMesh.neck_front(front.y - 0.08) - 0.04)
	for side in [-1.0, 1.0]:
		var start := center + tilt * Vector3(side * radius * sin(0.8), 0, -radius * cos(0.8))
		_wear("necklace", _segment(_neck, start, pendant, 0.011, vee))
	_wear("necklace", _sphere(_neck, 0.05, Vector3(1, 1.25, 0.5), pendant, vee, Vector3(-0.4, 0, 0)))
	var pearls := _item("necklace_pearls")
	pearls.roughness = 0.15
	pearls.rim = 0.6
	for k in 18:
		var a := TAU * k / 18.0
		var on_ring := tilt * Vector3(sin(a) * radius, 0, -cos(a) * radius)
		# A little lower at the front, like a real string of pearls.
		var droop := 0.03 * maxf(cos(a), 0.0)
		_wear("necklace_pearls", _sphere(_neck, 0.028, Vector3.ONE,
				center + on_ring + Vector3(0, -droop, 0), pearls, Vector3.ZERO, 8, 5))


## Footwear: one pair at a time. Relative to the knee, the ground is y = -0.43.
func _build_footwear() -> void:
	var white := _toon(Color("f4f4f4"))
	var dark_sole := _toon(Color("3b2a1e"))
	var wood_dark := _toon(WOOD.darkened(0.3))
	for knee in _knees:
		# Knee socks: up the whole shin to the knee, with a white stripe at the top.
		var socks := _item("socks")
		_wear("socks", _add(knee, _cylinder(0.058, 0.064, 0.37, 12), Vector3(0, -0.235, 0.0),
				Vector3.ONE, socks))
		_wear("socks", _add(knee, _cylinder(0.068, 0.068, 0.035, 12), Vector3(0, -0.06, 0.0),
				Vector3.ONE, white))
		_sock_feet.append(_wear("socks", _sphere(knee, 0.5, Vector3(0.2, 0.1, 0.34),
				Vector3(0, -0.395, -0.1), socks, Vector3.ZERO, 12, 6)))
		# Sneakers: chunky rounded shoe, white sole and laces.
		_wear("sneakers", _add(knee, _shoe(0.1, 0.38), Vector3(0, -0.37, -0.08),
				Vector3(1.1, 1.0, 0.75), _item("sneakers"), Vector3(PI / 2, 0, 0)))
		_wear("sneakers", _add(knee, _box(Vector3(0.23, 0.04, 0.38)), Vector3(0, -0.43, -0.08),
				Vector3.ONE, white))
		_wear("sneakers", _add(knee, _box(Vector3(0.1, 0.02, 0.12)), Vector3(0, -0.295, -0.15),
				Vector3.ONE, white))
		# Boots: rounded foot plus a short shaft around the ankle.
		var boots := _item("boots")
		_wear("boots", _add(knee, _shoe(0.1, 0.36), Vector3(0, -0.37, -0.07),
				Vector3(1.05, 1.0, 0.75), boots, Vector3(PI / 2, 0, 0)))
		# A short shaft, so socks show above it.
		_wear("boots", _add(knee, _cylinder(0.08, 0.085, 0.16, 12), Vector3(0, -0.29, 0.0),
				Vector3.ONE, boots))
		_wear("boots", _add(knee, _box(Vector3(0.22, 0.04, 0.36)), Vector3(0, -0.43, -0.07),
				Vector3.ONE, dark_sole))
		# Shoes: low and sleek, with a small heel.
		var shoes := _item("shoes")
		_wear("shoes", _add(knee, _shoe(0.085, 0.36), Vector3(0, -0.38, -0.08),
				Vector3(1.05, 1.0, 0.6), shoes, Vector3(PI / 2, 0, 0)))
		_wear("shoes", _add(knee, _box(Vector3(0.18, 0.025, 0.34)), Vector3(0, -0.425, -0.08),
				Vector3.ONE, dark_sole))
		_wear("shoes", _add(knee, _box(Vector3(0.12, 0.05, 0.07)), Vector3(0, -0.42, 0.06),
				Vector3.ONE, dark_sole))
		# Japanese sandals (geta): colored wooden board on two teeth, dark thong.
		var geta := _item("flip_flops")
		_wear("flip_flops", _add(knee, _box(Vector3(0.24, 0.04, 0.42)), Vector3(0, -0.37, -0.08),
				Vector3.ONE, geta))
		for z in [-0.2, 0.04]:
			_wear("flip_flops", _add(knee, _box(Vector3(0.22, 0.05, 0.05)), Vector3(0, -0.41, z),
					Vector3.ONE, wood_dark))
		for side in [-1.0, 1.0]:
			_wear("flip_flops", _add(knee, _box(Vector3(0.015, 0.03, 0.17)),
					Vector3(0.055 * side, -0.33, -0.16), Vector3.ONE, _toon(DARK),
					Vector3(0, 0.55 * side, 0)))




## Things on the back: one at a time, always on the back and standing off the
## feathers, so nothing sinks into the body.
func _build_back_items() -> void:
	var strap_dark := _toon(Color("3a2a22"))
	var on_back := Vector3(-0.55, 0, 0)
	# Backpack: rounded pack, flap, pocket and shoulder straps.
	var pack := _item("backpack")
	_wear("backpack", _sphere(_body_pivot, 0.5, Vector3(0.6, 0.58, 0.32), Vector3(0, 0.52, 0.44),
			pack, on_back))
	_wear("backpack", _sphere(_body_pivot, 0.5, Vector3(0.56, 0.18, 0.3), Vector3(0, 0.72, 0.36),
			pack, on_back))
	_wear("backpack", _add(_body_pivot, _box(Vector3(0.3, 0.16, 0.08)), Vector3(0, 0.42, 0.62),
			Vector3.ONE, strap_dark, on_back))
	for side in [-1.0, 1.0]:
		_wear("backpack", _add(_body_pivot, _torus(0.22, 0.26), Vector3(0.24 * side, 0.3, 0.0),
				Vector3(0.5, 1.3, 1.6), strap_dark, Vector3(0, 0, PI / 2))).set_meta("strap", true)
	# Shoulder bag: carried on the back.
	var bag := _item("bag")
	# Lies flat on the back (not standing up), with a flap over the top.
	_wear("bag", _sphere(_body_pivot, 0.5, Vector3(0.56, 0.34, 0.22), Vector3(0, 0.39, 0.46),
			bag, Vector3(-1.35, 0, 0)))
	_wear("bag", _sphere(_body_pivot, 0.5, Vector3(0.6, 0.1, 0.36), Vector3(0, 0.47, 0.42),
			bag, Vector3(-0.2, 0, 0)))
	# Superhero cape: tied at the shoulders, lies over the back and flies out
	# behind with speed (cape.gdshader).
	var cape := _item("cape")
	_wear("cape", _cape_mesh())
	_wear("cape", _add(_body_pivot, _torus(0.14, 0.2), Vector3(0, 0.4, -0.45), Vector3.ONE, cape,
			Vector3(-0.35, 0, 0)))
	# Bags with a pet: the bag on the back, the head popping out of the top and
	# looking back (at the camera and the swans behind).
	_pet_bag("dog_bag", PUPPY_MODEL)
	_pet_bag("cat_bag", KITTEN_MODEL)
	# Ostrich egg carried on the back in a sling.
	var sling := _item("ostrich_egg")
	_wear("ostrich_egg", _sphere(_body_pivot, 0.5, Vector3(0.42, 0.52, 0.42), Vector3(0, 0.6, 0.36),
			_toon(Color("f3ead8")), Vector3(-0.4, 0, 0)))
	_wear("ostrich_egg", _add(_body_pivot, _torus(0.2, 0.25), Vector3(0, 0.48, 0.34),
			Vector3(1.0, 0.6, 1.0), sling, Vector3(-0.4, 0, 0)))
	for side in [-1.0, 1.0]:
		_wear("ostrich_egg", _add(_body_pivot, _torus(0.22, 0.26), Vector3(0.22 * side, 0.3, 0.0),
				Vector3(0.5, 1.3, 1.6), sling, Vector3(0, 0, PI / 2))).set_meta("strap", true)
	# Hang it all from the swinging back pivot, keeping where each piece is.
	# The packs go on a pivot of their own, moved up the back towards the neck;
	# the cape and the straps around the body stay put.
	_back.position = Vector3(0, 0.45, 0.05)
	_body_pivot.add_child(_back)
	var pack_pivot := Node3D.new()
	pack_pivot.position = PACK_SHIFT
	_back.add_child(pack_pivot)
	var to_back := Transform3D(Basis(), -_back.position)
	for id: String in SwanLook.SLOTS["back"]:
		for mesh: MeshInstance3D in _item_meshes[id]:
			if mesh.get_parent() != _body_pivot:
				continue
			var xform := mesh.transform
			_body_pivot.remove_child(mesh)
			if id == "cape" or mesh.has_meta("strap"):
				_back.add_child(mesh)
			else:
				pack_pivot.add_child(mesh)
			mesh.transform = to_back * xform


## The cape at rest: a sheet lying over the back (and the tail tuft), standing
## off the feathers, from the shoulders to the tail. The shader lifts it.
func _cape_mesh() -> MeshInstance3D:
	var top_z := -0.24
	var hem_z := 0.62
	var width_top := 0.34
	var width_hem := 0.78
	var mat := ShaderMaterial.new()
	mat.shader = CAPE_SHADER
	mat.set_shader_parameter("top_y", _back_height(0.0, top_z) + 0.035)
	mat.set_shader_parameter("top_z", top_z)
	mat.set_shader_parameter("cape_length", 0.95)
	mat.set_shader_parameter("width_top", width_top)
	mat.set_shader_parameter("width_hem", width_hem)
	_cloth_mats["cape"] = mat
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var columns := 12
	var grid := []
	for j in rows + 1:
		var v := float(j) / rows
		var z := lerpf(top_z, hem_z, v)
		var width := lerpf(width_top, width_hem, v)
		var row := []
		for k in columns + 1:
			var u := float(k) / columns
			var x := (u - 0.5) * width
			row.append([Vector3(x, _back_height(x, z) + 0.035, z), Vector2(u, v)])
		grid.append(row)
	for j in rows:
		for k in columns:
			for corner: Array in [[j, k], [j, k + 1], [j + 1, k + 1], [j, k], [j + 1, k + 1], [j + 1, k]]:
				var point: Array = grid[corner[0]][corner[1]]
				st.set_uv(point[1])
				st.add_vertex(point[0])
	st.index()
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = mat
	_body_pivot.add_child(instance)
	_meshes.append(instance)
	return instance


## Height of the top of the body (and the tail tuft) at x, z (body space).
static func _back_height(x: float, z: float) -> float:
	var body := 0.425 * sqrt(maxf(0.0, 1.0 - pow(x / 0.5, 2.0) - pow(z / 0.65, 2.0)))
	var tuft_in := 1.0 - pow(x / 0.26, 2.0) - pow((z - 0.6) / 0.28, 2.0)
	var tuft := 0.2 + 0.2 * sqrt(tuft_in) if tuft_in > 0.0 else 0.0
	return maxf(body, tuft)


## A bag (the item's color) with a puppy or a kitten sitting in it, its head
## and chest out, looking behind (Meshy model with its texture, ADR 0025).
func _pet_bag(id: String, model: String) -> void:
	var bag := _item(id)
	_wear(id, _sphere(_body_pivot, 0.5, Vector3(0.5, 0.42, 0.32), Vector3(0, 0.52, 0.46), bag,
			Vector3(-0.55, 0, 0)))
	var pet := ModelKit.textured(model, PET_HEIGHT)
	var fur := _toon(Color.WHITE)
	fur.albedo_texture = (pet.surface_get_material(0) as BaseMaterial3D).albedo_texture
	_wear(id, _add(_body_pivot, pet, Vector3(0, 0.97 - PET_HEIGHT, 0.48), Vector3.ONE, fur))


## A thin capsule from `a` to `b` (chains, straps).
func _segment(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = a.distance_to(b) + radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 2
	var instance := _add(parent, mesh, (a + b) / 2.0, Vector3.ONE, mat)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	instance.basis = Basis(side, up, side.cross(up))
	return instance


func _build_effects() -> void:
	# Dust/smoke trail while accelerating.
	_smoke = _particles(48, 0.9, _particle_sphere(0.18), Color(0.92, 0.87, 0.8, 0.75))
	_smoke.position = Vector3(0, 0.2, 0.45)
	_smoke.direction = Vector3(0, 0.4, 1)
	_smoke.spread = 25.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.5
	_smoke.gravity = Vector3(0, 0.6, 0)
	_smoke.damping_min = 1.0
	_smoke.damping_max = 2.0
	_smoke.scale_amount_min = 0.6
	_smoke.scale_amount_max = 1.2
	_smoke.scale_amount_curve = _curve(0.5, 1.8)

	# Ring of dust when landing.
	_land_dust = _particles(20, 0.6, _particle_sphere(0.16), Color(0.92, 0.86, 0.76, 0.85))
	_land_dust.position = Vector3(0, 0.08, 0)
	_land_dust.one_shot = true
	_land_dust.explosiveness = 1.0
	_land_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_land_dust.emission_ring_axis = Vector3.UP
	_land_dust.emission_ring_radius = 0.35
	_land_dust.emission_ring_inner_radius = 0.2
	_land_dust.emission_ring_height = 0.0
	_land_dust.direction = Vector3(1, 0, 0)
	_land_dust.spread = 180.0
	_land_dust.flatness = 1.0
	_land_dust.initial_velocity_min = 2.0
	_land_dust.initial_velocity_max = 3.5
	_land_dust.gravity = Vector3(0, 0.8, 0)
	_land_dust.damping_min = 4.0
	_land_dust.damping_max = 6.0
	_land_dust.scale_amount_curve = _curve(0.6, 1.6)

	# Water splashing at the feet while wading (and when drowning).
	_splash = _particles(40, 0.6, _particle_sphere(0.07), Color(0.85, 0.95, 1.0, 0.9))
	_splash.position = Vector3(0, 0.1, 0)
	_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_splash.emission_sphere_radius = 0.35
	_splash.direction = Vector3(0, 1, 0.4)
	_splash.spread = 40.0
	_splash.initial_velocity_min = 2.0
	_splash.initial_velocity_max = 3.5
	_splash.gravity = Vector3(0, -9.8, 0)

	# Sweat drops flying off the head on hard climbs.
	_sweat = CPUParticles3D.new()
	_sweat.emitting = false
	_sweat.local_coords = false
	_sweat.amount = 10
	_sweat.lifetime = 0.7
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.14
	drop.radial_segments = 8
	drop.rings = 4
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.7, 0.9, 1.0, 0.9)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.rim_enabled = true
	drop_mat.rim = 1.0
	drop.material = drop_mat
	_sweat.mesh = drop
	_sweat.particle_flag_align_y = true
	_sweat.direction = Vector3(0, 1, 0.3)
	_sweat.spread = 70.0
	_sweat.initial_velocity_min = 1.5
	_sweat.initial_velocity_max = 2.8
	_sweat.gravity = Vector3(0, -9.8, 0)
	_sweat.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sweat.emission_sphere_radius = 0.18
	_head.add_child(_sweat)

	# Speed streaks flying back while the turbo pushes.
	var boost_streak := BoxMesh.new()
	boost_streak.size = Vector3(0.03, 0.9, 0.03)
	boost_streak.material = _particle_material()
	_boost = _particles(40, 0.4, boost_streak, Color(0.75, 1.0, 1.0, 0.85))
	_boost.position = Vector3(0, 1.1, 0.4)
	_boost.particle_flag_align_y = true
	_boost.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_boost.emission_box_extents = Vector3(0.7, 0.5, 0.3)
	_boost.direction = Vector3(0, 0.05, 1)
	_boost.spread = 6.0
	_boost.initial_velocity_min = 6.0
	_boost.initial_velocity_max = 9.0
	_boost.gravity = Vector3.ZERO

	# Wind gusts from the open wings while braking.
	for side in [-1.0, 1.0]:
		var streak := BoxMesh.new()
		streak.size = Vector3(0.025, 0.6, 0.025)
		streak.material = _particle_material()
		var wind := _particles(24, 0.35, streak, Color(1, 1, 1, 0.8))
		wind.position = Vector3(1.0 * side, 1.25, 0.0)
		wind.particle_flag_align_y = true
		wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		wind.emission_box_extents = Vector3(0.15, 0.3, 0.5)
		wind.direction = Vector3(0.8 * side, 0.15, -0.6)
		wind.spread = 15.0
		wind.initial_velocity_min = 5.0
		wind.initial_velocity_max = 8.0
		wind.gravity = Vector3.ZERO
		_wind.append(wind)


func _particles(amount: int, lifetime: float, mesh: Mesh, color: Color) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.local_coords = false
	particles.amount = amount
	particles.lifetime = lifetime
	particles.mesh = mesh
	particles.color_ramp = _fade(color)
	add_child(particles)
	return particles


# --- Helpers ------------------------------------------------------------

func _sphere(parent: Node3D, radius: float, scl: Vector3, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, radial := 18, rings := 9) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = _seg(radial)
	mesh.rings = _seg(rings)
	return _add(parent, mesh, pos, scl, mat, rot)


func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = _seg(14)
	mesh.rings = _seg(6)
	return _add(parent, mesh, pos, Vector3.ONE, mat, rot)


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, scl: Vector3, mat: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.scale = scl
	_add_outline(mat)
	instance.material_override = mat
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


## Segment count for a round part: more of them with high scenery detail.
static func _seg(count: int) -> int:
	return roundi(count * SMOOTH_SEGMENTS) if Settings.detail >= 2 else count


static func _dome(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = _seg(16)
	mesh.rings = _seg(6)
	return mesh


static func _cylinder(bottom: float, top: float, height: float, radial := 12) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = _seg(radial)
	mesh.rings = 1
	return mesh


static func _torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = _seg(20)
	mesh.ring_segments = _seg(6)
	return mesh


static func _shoe(radius: float, length: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	mesh.radial_segments = _seg(12)
	mesh.rings = _seg(4)
	return mesh


static func _box(box_size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return mesh


static func _toon(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	Toon.style(mat, Toon.RIM)
	return mat


static func _particle_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	return mat


static func _particle_sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = _particle_material()
	return mesh


static func _curve(start: float, end: float) -> Curve:
	var curve := Curve.new()
	curve.max_value = maxf(start, end)
	curve.add_point(Vector2(0, start))
	curve.add_point(Vector2(1, end))
	return curve


static func _fade(color: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.set_color(0, color)
	gradient.set_color(1, Color(color, 0.0))
	return gradient


static func _add_outline(mat: Material) -> void:
	if mat == null or mat.next_pass != null or Settings.lite():
		return
	if mat is ShaderMaterial and mat.shader == LENS_SHADER:
		return
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = Color("2a2a30")
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = OUTLINE_WIDTH
		_outline.disable_receive_shadows = true
	mat.next_pass = _outline


## Lite mode: small parts are a few pixels on a swan far away. Not drawing
## them there saves a draw call each (a swan has dozens of parts).
func _hide_small_parts_far() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		var size := (_to_root(part) * part.get_aabb()).size
		if maxf(size.x, maxf(size.y, size.z)) < LITE_SMALL_PART:
			part.visibility_range_end = LITE_SMALL_RANGE


## A part's transform relative to the swan (the swan is built before it is in
## the scene tree, so there is no global transform yet).
func _to_root(node: Node3D) -> Transform3D:
	var xform := node.transform
	var parent := node.get_parent()
	while parent != self and parent is Node3D:
		xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform


## Called when the swan honks: a quick toss of the head.
func honk() -> void:
	_honk = 1.0


## World position of a body part, for the wardrobe camera:
## "head", "neck", "body", "back", "feet" (anything else: the whole swan).
func anchor(zone: String) -> Vector3:
	match zone:
		"head":
			return _head.global_position
		"neck":
			return _neck.to_global(Vector3(0, 0.3, -0.15))
		"body":
			return _body_pivot.global_position
		"back":
			return _back.global_position
		"feet":
			return global_position + Vector3(0, 0.3, 0)
	return global_position + Vector3(0, 1.3, 0)


## Podium: a medal on a ribbon around the neck.
## Returns where the medal hangs (neck space).
func hang_medal(color: Color) -> Vector3:
	# Hung like the V necklace: the ribbon goes around the neck where necklaces
	# sit and the medal hangs just below the front.
	var parts := SwanMesh.parts(HEAD_SCALE)
	var center: Vector3 = parts.collar_center
	var radius: float = parts.collar_radius
	var tilt := Basis(Vector3.RIGHT, parts.collar_tilt)
	var y := center.y - 0.16
	var at := Vector3(0, y, SwanMesh.neck_front(y) - 0.04)
	var ribbon := _toon(Color("2f6fe0"))
	for side in [-1.0, 1.0]:
		var start := center + tilt * Vector3(side * radius, 0, 0)
		_segment(_neck, start, at + Vector3(0.02 * side, 0.05, 0), 0.012, ribbon)
	_medal(_neck, at, color, Vector3(parts.collar_tilt * 0.5, 0, 0))
	return at


## Last place celebrates as if it had won: a "1" medal on the neck, one wing
## raised high and waving, winking and laughing with the beak wide open, legs
## apart, bouncing.
func celebrate(medal: Color) -> void:
	_celebrating = true
	var at := hang_medal(medal)
	var number := Label3D.new()
	number.text = "1"
	number.font_size = 64
	number.outline_size = 0
	number.pixel_size = 0.0022
	number.modulate = Color("6b4a10")
	number.position = at + Vector3(0, 0, -0.035)
	number.rotation = Vector3(SwanMesh.parts(HEAD_SCALE).collar_tilt * 0.5, PI, 0)
	number.double_sided = false
	_neck.add_child(number)
	# Lower beak that opens wide, with a pink tongue.
	var tip: Vector3 = SwanMesh.parts(HEAD_SCALE).beak_tip
	_jaw.position = Vector3(0, tip.y - 0.05, tip.z + 0.3)
	_head.add_child(_jaw)
	_add(_jaw, _cylinder(0.07, 0.012, 0.26, 12), Vector3(0, -0.01, -0.13), Vector3(1, 0.55, 1),
			_toon(BEAK_COLOR.darkened(0.08)), Vector3(-PI / 2, 0, 0))
	_sphere(_jaw, 0.05, Vector3(1.0, 0.35, 1.6), Vector3(0, 0.01, -0.1), _toon(Color("e8607a")))


## The celebration pose, on top of the normal animation.
func _celebrate_pose() -> void:
	var t := Time.get_ticks_msec() * 0.001
	# One wing up high, waving.
	_wing_r.rotation = Vector3(0.75, 0.2, 2.0 + sin(t * 9.0) * 0.12)
	_wing_l.rotation = Vector3(0.6, -0.3, -0.35)
	_jaw.rotation.x = -0.6 - sin(t * 14.0) * 0.12
	_head_joint.rotation.x -= 0.35
	_head_joint.rotation.z = sin(t * 3.0) * 0.12
	_body_pivot.rotation.z = sin(t * 3.0) * 0.08
	_body_pivot.position.y -= 0.06 + absf(sin(t * 6.0)) * 0.05
	# Legs wide apart, knees bent.
	_hips[0].rotation.z = -0.32
	_hips[1].rotation.z = 0.32


func _medal(parent: Node3D, at: Vector3, color: Color, rot: Vector3) -> void:
	var metal := _toon(color)
	metal.metallic = 0.8
	metal.roughness = 0.25
	_add(parent, _cylinder(0.09, 0.09, 0.025, 20), at, Vector3.ONE, metal, rot + Vector3(PI / 2, 0, 0))
	_add(parent, _cylinder(0.06, 0.06, 0.03, 20), at + Vector3(0, 0, -0.005), Vector3.ONE,
			_toon(color.lightened(0.25)), rot + Vector3(PI / 2, 0, 0))


## A light dance, on top of the idle animation (each swan a little off-beat).
func _dance_pose() -> void:
	var t := Time.get_ticks_msec() * 0.001 * 4.2 + _dance_offset
	_body_pivot.rotation.z = sin(t) * 0.1
	_body_pivot.position.y -= absf(sin(t)) * 0.06
	_head_joint.rotation.z = sin(t + 0.6) * 0.15
	_head_joint.rotation.x += sin(t * 2.0) * 0.08
	_wing_l.rotation = Vector3(0.0, 0.0, -0.25 - maxf(sin(t), 0.0) * 0.35)
	_wing_r.rotation = Vector3(0.0, 0.0, 0.25 + maxf(-sin(t), 0.0) * 0.35)
	# Tapping feet: one knee lifts, then the other.
	_hips[0].rotation.x = -maxf(sin(t), 0.0) * 0.35
	_hips[1].rotation.x = -maxf(-sin(t), 0.0) * 0.35
