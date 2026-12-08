class_name Swan
extends Node3D
## A racing swan: a brain decides, SwanMotor moves, SwanModel shows.
## The simulation runs at a fixed tick (deterministic); rendering
## interpolates between ticks so it stays smooth at any frame rate.

## Every swan joins this group (the player's horn looks for a rival in it).
const GROUP := &"swans"
## The horn's toots: the pitch of each honk, HONK_GAP seconds apart (single,
## double, falling, rising "honk?", three quick ones, a low one).
const TOOTS := [[1.0], [1.0, 1.0], [1.06, 0.9], [0.95, 1.18], [1.1, 1.1, 1.1], [0.8]]
const HONK_GAP := 0.24
## A rival up to this far (m) in front of the player (cosine of the angle off
## its heading) honks back at the player's horn.
const HONK_BACK_RANGE := 20.0
const HONK_BACK_CONE := 0.6
## A swan closer than this to the camera (one passing it) is hidden: it would
## fill the screen from the inside.
const NEAR_CAMERA := 2.0
## Name labels closer than this to the camera are hidden (they would be huge).
const LABEL_NEAR := 4.0

## The frame whose name labels were already laid out (one swan does it for all).
static var _labels_frame := -1
const TICK := 1.0 / 60.0
## Seconds without control after bumping into the forest.
const STUN_TIME := 2.5
## Seconds of the drowning animation before the swan is put back on the track.
const DROWN_TIME := 1.8
## Seconds of blinking (fading in) after coming back from the water.
const BLINK_TIME := 5.0
## Blinking after being put past an obstacle it ran into.
const OBSTACLE_BLINK_TIME := 2.0
## Seconds of falling into space (off an edge or through a hole) before the
## swan is put back on the course, and how fast it drops.
const FALL_TIME := 3.0
const FALL_GRAVITY := 9.8

## Fell too deep into the sea (to show a warning).
signal drowned
## Fell off the course into space (to show a warning).
signal fell

var brain: SwanBrain
var look := SwanLook.new()
var motor := SwanMotor.new()
var intent := SwanIntent.new()
var model := SwanModel.new()
## When false the swan ignores its brain (countdown, results).
var controls_enabled := true
## No sounds at all (the demo race behind the home menu).
var quiet := false
## Called after every simulation tick with this swan (terrain, laps, timing).
var on_tick: Callable
## Height of the ground under the swan (sand 0, lower in the sea). Set by the track.
var ground_y := 0.0
## True while wading in the sea (set by the track): slow, wet, splashing.
var in_water := false
## Place at the finish (1 = winner, 0 = still racing) and how many raced.
var finish_place := 0
var field_size := 1
## Tilt of the ground under the swan (radians), set by the track.
var ground_pitch := 0.0
var ground_roll := 0.0

var _accumulator := 0.0
var _previous_position := Vector3.ZERO
var _previous_heading := 0.0
var _name_label := Label3D.new()
var _step_player := _make_player(-8.0)
var _jump_player := _make_player(-6.0)
var _land_player := _make_player(-4.0)
var _bump_player := _make_player(-2.0)
var _stun := 0.0
var _recover_heading := 0.0
## Seconds left in which walls can't daze this swan again (CourseRules): after
## a wall daze it rides along the wall out of the curve instead of hitting it
## over and over.
var wall_grace := 0.0
## Touching a course's side wall or fence this tick (CourseRules): it loses
## speed only when it reaches the wall, not every tick it rides along it.
var on_wall := false
var _render_ground := 0.0
var _drown := 0.0
var _respawn_position := Vector3.ZERO
var _respawn_heading := 0.0
var _blink := 0.0
var _pet_player := _make_player(-6.0)
var _pet_timer := 3.0
var _horn_player := _make_player(-2.0)
var _horn_cooldown := 0.0
## The honks still to play in this toot (pitch of each) and the seconds to the
## next one.
var _toot: Array = []
var _next_honk_in := 0.0
## Seconds until this swan honks back at the player (negative: not asked).
var _honk_back_in := -1.0
## The pet's answer to the horn, and the seconds until it plays.
var _pet_answer: AudioStream
var _pet_answer_in := 0.0
var _lose_player := AudioStreamPlayer.new()
var _drown_bubbles := DrownBubbles.new()
## Falling into space instead of drowning (same timer and comeback).
var _falling := false
var _drown_length := DROWN_TIME
var _scream_player := _make_player(0.0)


func _ready() -> void:
	add_child(model)
	_name_label.position = Vector3(0, 3.0, 0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 48
	_name_label.outline_size = 12
	_name_label.pixel_size = 0.006
	add_child(_name_label)
	_step_player.stream = Sfx.footsteps()
	_step_player.max_polyphony = 4
	_jump_player.stream = Sfx.jump()
	_land_player.stream = Sfx.land()
	_bump_player.stream = Sfx.land()
	_bump_player.pitch_scale = 0.6
	_scream_player.stream = Sfx.scream()
	add_to_group(GROUP)
	_horn_player.max_polyphony = 3
	_scream_player.unit_size = 14.0
	for player in [_step_player, _jump_player, _land_player, _bump_player, _pet_player, _horn_player,
			_scream_player]:
		if quiet:
			player.volume_db = -80.0
		add_child(player)
	model.stepped.connect(_on_stepped)
	_lose_player.stream = Sfx.lose()
	_lose_player.bus = &"SFX"
	add_child(_lose_player)
	if quiet:
		_drown_bubbles.quiet = true
	add_child(_drown_bubbles)
	set_look(look)
	_previous_position = motor.position
	_previous_heading = motor.heading


func set_look(new_look: SwanLook) -> void:
	look = new_look
	model.apply_look(look)
	_name_label.text = look.nickname


func _process(delta: float) -> void:
	_accumulator += minf(delta, 0.25)
	var jumped := false
	var landed := false
	var fall_speed := 0.0
	while _accumulator >= TICK:
		_previous_position = motor.position
		_previous_heading = motor.heading
		wall_grace = maxf(wall_grace - TICK, 0.0)
		if _drown > 0.0:
			_drown -= TICK
			intent.reset()
			motor.speed = 0.0
			if _drown <= 0.0:
				_respawn()
		elif _stun > 0.0:
			# Dazed after hitting the forest: no control, turn back to the race.
			_stun -= TICK
			intent.reset()
			motor.heading = lerp_angle(motor.heading, _recover_heading, 0.05)
		elif brain and controls_enabled:
			brain.update_intent(intent, TICK)
		else:
			intent.reset()
		var vertical_before := motor.vertical_velocity
		motor.step(intent, TICK)
		if on_tick.is_valid():
			on_tick.call(self)
		jumped = jumped or motor.jumped
		if motor.landed:
			landed = true
			fall_speed = -vertical_before
		_accumulator -= TICK
	var alpha := _accumulator / TICK
	position = _previous_position.lerp(motor.position, alpha)
	# Follow the ground closely (it is smooth now); only soften real steps.
	_render_ground = lerpf(_render_ground, ground_y, 1.0 - exp(-40.0 * delta))
	position.y += _render_ground
	var sinking := 1.0 - _drown / _drown_length if _drown > 0.0 else 0.0
	if _falling and _drown > 0.0:
		# Down into space, faster and faster.
		var fallen := _drown_length - _drown
		position.y -= 0.5 * FALL_GRAVITY * fallen * fallen
	else:
		position.y -= sinking * 1.2
	model.drowning = sinking if _drown > 0.0 else 0.0
	if _blink > 0.0:
		_blink = maxf(_blink - delta, 0.0)
		# Fades in from see-through to solid, blinking all the way.
		var shown := 1.0 - _blink / BLINK_TIME
		var on := fmod(_blink, 0.25) > 0.1
		model.set_fade(maxf(shown, 0.15) * (1.0 if on else 0.4) if _blink > 0.0 else 1.0)
	rotation.y = lerp_angle(_previous_heading, motor.heading, alpha)
	if _falling and _drown > 0.0:
		# Tumbling while it falls.
		rotation.y += (_drown_length - _drown) * 7.0
	# Lean with the ground: nose up on climbs, tilted on banked curves.
	var tilt := 1.0 - exp(-8.0 * delta)
	rotation.x = lerpf(rotation.x, ground_pitch, tilt)
	rotation.z = lerpf(rotation.z, ground_roll, tilt)
	if jumped:
		model.take_off()
		_jump_player.pitch_scale = randf_range(0.95, 1.05)
		_jump_player.play()
	if landed:
		var strength := clampf(fall_speed / SwanMotor.JUMP_VELOCITY, 0.0, 1.0)
		model.land(strength)
		_land_player.volume_db = linear_to_db(lerpf(0.5, 1.0, strength)) - 4.0
		_land_player.play()
	_update_pet(delta)
	_update_horn(delta)
	model.expression = _face()
	model.wet = in_water
	model.boosting = motor.boosting
	model.gliding = not motor.on_ground and motor.vertical_velocity < 0.0
	model.skiing = motor.skiing
	model.effort = clampf((motor.slope - 0.04) * 10.0, 0.0, 1.0) * (1.0 if intent.accel > 0.3 else 0.4)
	model.animate(delta, motor.speed_ratio(), intent.steer, intent.accel,
			intent.brake if motor.braking else 0.0,
			motor.on_ground)
	_update_view()


func _update_view() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Measured to the body and to the head, high on the long neck.
	var eye := cam.global_position
	model.visible = minf(eye.distance_to(global_position + Vector3.UP), eye.distance_to(
			global_position + Vector3.UP * 2.3)) > NEAR_CAMERA
	var frame := Engine.get_process_frames()
	if _labels_frame != frame:
		_labels_frame = frame
		_layout_labels(get_tree(), cam)


## Shows the name labels that fit: the nearest first, and a label that would
## cover one already shown (swans in a bunch far ahead) stays hidden.
static func _layout_labels(tree: SceneTree, cam: Camera3D) -> void:
	var from := cam.global_position
	var swans: Array[Node] = tree.get_nodes_in_group(GROUP)
	swans.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return from.distance_squared_to(a.global_position) < from.distance_squared_to(b.global_position))
	var view := cam.get_viewport().get_visible_rect().size
	var tan_half := tan(deg_to_rad(cam.fov) * 0.5)
	var taken: Array[Rect2] = []
	for swan: Swan in swans:
		var label := swan._name_label
		var at := label.global_position
		var distance := from.distance_to(at)
		var shown := swan.is_visible_in_tree() and label.text != "" and distance > LABEL_NEAR \
				and not cam.is_position_behind(at)
		if shown:
			# The label's size on screen, from its size in meters.
			var to_pixels := view.y / (2.0 * tan_half * distance)
			var size := Vector2(label.text.length() * 0.55, 1.2) * label.font_size * label.pixel_size * to_pixels
			var rect := Rect2(cam.unproject_position(at) - size * 0.5, size)
			for other in taken:
				if other.intersects(rect):
					shown = false
					break
			if shown:
				taken.append(rect)
		label.visible = shown


func is_stunned() -> bool:
	return _stun > 0.0


## Hit the forest: stop, daze for a moment, then face `race_heading` again.
func bump(race_heading: float) -> void:
	motor.speed = 0.0
	_stun = STUN_TIME
	_recover_heading = race_heading
	model.daze()
	_bump_player.play()


func _on_stepped(strength: float, _foot: int) -> void:
	_step_player.volume_db = linear_to_db(lerpf(0.4, 1.0, strength)) - 8.0
	_step_player.play()


static func _make_player(volume_db: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.bus = &"SFX"
	player.volume_db = volume_db
	player.unit_size = 6.0
	player.position = Vector3(0, 0.3, 0)
	return player


func is_drowning() -> bool:
	return _drown > 0.0


## Too deep in the sea: sink and flap for a moment, then come back at
## `at` (on the racing line), stopped and facing `heading`.
func drown(at: Vector3, heading: float) -> void:
	_falling = false
	_drown_length = DROWN_TIME
	_drown = DROWN_TIME
	_respawn_position = at
	_respawn_heading = heading
	motor.speed = 0.0
	drowned.emit()
	# The losing jingle is for the player only.
	if brain is PlayerInput:
		_lose_player.play()
	_drown_bubbles.release(global_position + Vector3(0, 1.6, 0))


## Off the edge of a space course (or through a hole): screams and falls,
## tumbling, then comes back at `at`, stopped and facing `heading`, blinking.
func fall(at: Vector3, heading: float) -> void:
	_falling = true
	_drown_length = FALL_TIME
	_drown = FALL_TIME
	_respawn_position = at
	_respawn_heading = heading
	motor.speed = 0.0
	fell.emit()
	_scream_player.pitch_scale = randf_range(0.92, 1.08)
	_scream_player.play()


func _respawn() -> void:
	_falling = false
	motor.position = _respawn_position
	motor.heading = _respawn_heading
	motor.speed = 0.0
	motor.vertical_velocity = 0.0
	motor.on_ground = true
	_previous_position = motor.position
	_previous_heading = motor.heading
	_render_ground = ground_y
	in_water = false
	_blink = BLINK_TIME


## A pet in the bag makes noise now and then (and when the swan bumps).
func _update_pet(delta: float) -> void:
	var sound: AudioStream = null
	if look.is_wearing("dog_bag"):
		sound = Sfx.bark()
	elif look.is_wearing("cat_bag"):
		sound = Sfx.meow()
	if sound == null:
		return
	_pet_timer -= delta
	if _pet_timer <= 0.0 or (is_stunned() and _pet_timer > 1.0 and _stun > STUN_TIME - 0.1):
		_pet_timer = randf_range(5.0, 11.0)
		_pet_player.stream = sound
		_pet_player.pitch_scale = randf_range(0.92, 1.08)
		_pet_player.play()


## Horn button: the swan always honks; a pet in the bag answers right after,
## barking or meowing. A rival just ahead of the player honks back.
func _update_horn(delta: float) -> void:
	_horn_cooldown -= delta
	if _pet_answer:
		_pet_answer_in -= delta
		if _pet_answer_in <= 0.0:
			_pet_player.stream = _pet_answer
			_pet_player.pitch_scale = randf_range(0.92, 1.08)
			_pet_player.play()
			_pet_answer = null
	if not _toot.is_empty():
		_next_honk_in -= delta
		if _next_honk_in <= 0.0:
			_horn_player.pitch_scale = horn_voice() * float(_toot.pop_front()) * randf_range(0.97, 1.03)
			_horn_player.play()
			model.honk()
			_next_honk_in = HONK_GAP
	if _honk_back_in >= 0.0:
		_honk_back_in -= delta
		if _honk_back_in < 0.0:
			honk()
	if brain is PlayerInput and controls_enabled and Input.is_action_just_pressed("horn") \
			and honk():
		var rival := _rival_ahead()
		if rival and rival._honk_back_in < 0.0 and rival._toot.is_empty():
			rival._honk_back_in = _toot.size() * HONK_GAP + randf_range(0.35, 0.7)


## Toots the horn (one of TOOTS, picked at random). False while the last one
## is still on.
func honk() -> bool:
	if _horn_cooldown > 0.0 or not _toot.is_empty():
		return false
	_horn_player.stream = Sfx.honk()
	_toot = TOOTS.pick_random().duplicate()
	_next_honk_in = 0.0
	_horn_cooldown = 0.35 + (_toot.size() - 1) * HONK_GAP
	var answer: AudioStream = null
	if look.is_wearing("dog_bag"):
		answer = Sfx.bark()
	elif look.is_wearing("cat_bag"):
		answer = Sfx.meow()
	if answer:
		_pet_answer = answer
		_pet_answer_in = (_toot.size() - 1) * HONK_GAP + _horn_player.stream.get_length() * 0.8
		# Not on top of its own chatter: the next one waits a few seconds.
		_pet_timer = maxf(_pet_timer, 4.0)
	return true


## Each swan has its own horn: higher or lower, from its nickname.
func horn_voice() -> float:
	return 0.82 + 0.4 * float(absi(look.nickname.hash()) % 101) / 100.0


## The closest other swan within HONK_BACK_RANGE in front of this one.
func _rival_ahead() -> Swan:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var best: Swan = null
	var best_distance := HONK_BACK_RANGE
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as Swan
		if other == null or other == self or not other.visible:
			continue
		var to := other.global_position - global_position
		to.y = 0.0
		var distance := to.length()
		if distance < best_distance and distance > 0.01 and to.normalized().dot(forward) > HONK_BACK_CONE:
			best = other
			best_distance = distance
	return best


## The face fits the moment: dizzy, crying, surprised, determined, laughing.
func _face() -> SwanModel.Face:
	if is_stunned():
		return SwanModel.Face.DIZZY
	if _drown > 0.0 or (finish_place > 1 and finish_place == field_size):
		return SwanModel.Face.CRY
	if finish_place == 1:
		return SwanModel.Face.LAUGH
	if not motor.on_ground:
		return SwanModel.Face.SURPRISED
	if motor.boosting or model.effort > 0.5:
		return SwanModel.Face.ANGRY
	return SwanModel.Face.HAPPY


## Ran over a speed pad: a push forward and a whoosh.
func hit_pad() -> void:
	motor.pad_time = SwanMotor.PAD_TIME
	_jump_player.pitch_scale = 1.6
	_jump_player.play()


## Ran into an obstacle: stops and reappears right past it, blinking for a
## moment (like after drowning, but at once).
func teleport(at: Vector3, heading: float) -> void:
	_respawn_position = at
	_respawn_heading = heading
	_respawn()
	_blink = OBSTACLE_BLINK_TIME
	_bump_player.play()
