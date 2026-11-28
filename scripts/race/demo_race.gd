class_name DemoRace
extends Node3D
## Home screen background: a race of random AI swans seen from a drone, on a
## random map. Every MAP_TIME seconds it moves to another random map (never the
## same one twice in a row), starting somewhere along it.
##
## Each map is built inside its own stage node (scenery, sky and sun come with
## the map) and freed whole on the next change. Building a map's scenery takes
## from 0.1 to 4 s (more on a phone), so the next map is built on a worker
## thread (Background) while the current one shows; the change only puts the
## ready stage in. If it is not ready in time, the current map runs on. Until
## the first map is ready the home shows just the sky. The map only changes
## while the demo is on screen.

const MAP_TIME := 15.0
const RACERS := 8
## Drone: height over the pack, distance behind it, orbit speed (rad/s).
const DRONE_HEIGHT := 40.0
const DRONE_BACK := 30.0
const DRONE_ORBIT := 0.12
## Grid: rows of two, this far apart (m), and this far from the middle.
const GRID_ROW := 4.5
const GRID_SIDE := 3.0
## On point-to-point courses, room ahead of the pack for the whole round (m).
const COURSE_RUNWAY := 260.0

var _camera := Camera3D.new()
var _stage: Node3D
## Sky behind the menu until the first map is ready.
var _waiting_sky: Node3D
## The next map, built off the main thread: {id, stage, track}, or empty.
var _next := {}
var _building := false
var _map_id := ""
## The track of the map on show: an IslandTrack or a CourseTrack.
var _track: RefCounted
var _swans: Array[Swan] = []
var _timer := 0.0
var _orbit := 0.0
var _focus := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_camera.fov = 55.0
	# The mountains around some courses are far away.
	_camera.far = 3000.0
	add_child(_camera)
	_waiting_sky = Node3D.new()
	Scenery.add_environment(_waiting_sky)
	add_child(_waiting_sky)
	_camera.position = Vector3(0, DRONE_HEIGHT, DRONE_BACK)
	_camera.look_at(Vector3.ZERO)
	_prepare_next()


func make_current() -> void:
	_camera.make_current()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0 and _camera.current and not _next.is_empty():
		_show_next()
	TrackRules.push_apart(_swans)
	_move_drone(delta)


## Starts building another random map (never the one on show) off the main
## thread. The stage stays out of the scene tree until _show_next.
func _prepare_next() -> void:
	if _building:
		return
	_building = true
	var choices: Array[String] = []
	for entry: Dictionary in Maps.LIST:
		if entry.id != _map_id:
			choices.append(entry.id)
	var id: String = choices[_rng.randi() % choices.size()]
	var me: WeakRef = weakref(self)
	Background.run(func() -> void:
		var stage := Node3D.new()
		var track: RefCounted = Maps.make_course(id)
		if track:
			(track as CourseTrack).build_scenery(stage)
		else:
			track = IslandTrack.new()
			Scenery.add_environment(stage)
			IslandScenery.build(stage, track, 1234)
			IslandScenery.build_features(stage, track)
		(func() -> void:
			var demo: DemoRace = me.get_ref()
			if demo == null:
				stage.free()
				return
			demo._building = false
			demo._next = {"id": id, "stage": stage, "track": track}
			if demo._stage == null:
				demo._show_next()).call_deferred())


## Puts the prepared map in (freeing the old one), with new swans on it, and
## starts preparing the one after.
func _show_next() -> void:
	_timer = MAP_TIME
	if _stage:
		_stage.queue_free()
	if _waiting_sky:
		_waiting_sky.queue_free()
		_waiting_sky = null
	_map_id = _next.id
	_stage = _next.stage
	_track = _next.track
	_next = {}
	add_child(_stage)
	_swans.clear()
	if _track is CourseTrack:
		_spawn_on_course(_track)
	else:
		_spawn_on_island(_track)
	_focus = _pack_center()
	_orbit = _rng.randf_range(-0.6, 0.6)
	_move_drone(10.0)
	_prepare_next()


func _spawn_on_island(track: IslandTrack) -> void:
	# Start somewhere around the lap, so each round shows another stretch.
	var start := _rng.randf_range(0.0, IslandTrack.LAP_LENGTH)
	var used := []
	for slot in RACERS:
		var at := fposmod(start - slot / 2 * GRID_ROW, IslandTrack.LAP_LENGTH)
		var i := track.index_at(at)
		var swan := _new_swan(track.edge(i, _side(slot)), track.heading_at(i), used)
		var laps := LapTracker.new(track)
		laps.hint = i
		laps.distance = at
		var bot := BotBrain.new(_rng.randf_range(0.4, 1.0), _rng.randi())
		bot.track = track
		bot.swan = swan
		bot.laps = laps
		swan.brain = bot
		swan.on_tick = func(s: Swan) -> void:
			laps.update(s.motor.position, Swan.TICK, false)
			TrackRules.apply(s, laps, track)
		_add_swan(swan)


func _spawn_on_course(track: CourseTrack) -> void:
	# Loops: anywhere around the lap. Point to point: anywhere with room ahead.
	var start := _rng.randf_range(0.0, track.length)
	if not track.looped:
		var first := track.start_distance + RACERS / 2 * GRID_ROW
		start = _rng.randf_range(first, maxf(first, track.length - COURSE_RUNWAY))
	var used := []
	for slot in RACERS:
		var at := start - slot / 2 * GRID_ROW
		at = fposmod(at, track.length) if track.looped else maxf(at, 1.0)
		var i := track.index_at(at)
		var swan := _new_swan(track.edge(i, _side(slot)), track.heading_at(i), used)
		swan.motor.skiing = track.terrain(at) == CourseTrack.Terrain.SNOW
		swan.ground_y = track.ground_height_at(at, 0.0)
		var tracker := CourseTracker.new(track)
		tracker.hint = i
		tracker.distance = at
		var bot := CourseBotBrain.new(_rng.randf_range(0.4, 1.0), _rng.randi())
		bot.track = track
		bot.swan = swan
		bot.tracker = tracker
		swan.brain = bot
		swan.on_tick = func(s: Swan) -> void:
			tracker.update(s.motor.position, false, Swan.TICK)
			CourseRules.apply(s, tracker, track)
		_add_swan(swan)


## A quiet bot swan with a random look, rolling at `spot` facing `heading`.
func _new_swan(spot: Vector2, heading: float, used: Array) -> Swan:
	var nobody := SwanLook.new()
	nobody.nickname = ""
	var swan := Swan.new()
	swan.motor.position = Vector3(spot.x, 0.0, spot.y)
	swan.motor.heading = heading
	swan.motor.speed = 9.0
	swan.look = BotLooks.make(_rng, nobody, used)
	swan.quiet = true
	swan.field_size = RACERS
	return swan


func _add_swan(swan: Swan) -> void:
	_stage.add_child(swan)
	var footprints := Footprints.new()
	footprints.swan = swan
	_stage.add_child(footprints)
	_swans.append(swan)


## Left or right of the middle, by grid slot.
static func _side(slot: int) -> float:
	return (-1.0 if slot % 2 == 0 else 1.0) * GRID_SIDE


func _pack_center() -> Vector3:
	var sum := Vector3.ZERO
	for swan in _swans:
		sum += swan.motor.position
	return sum / maxf(_swans.size(), 1)


## High above and behind the pack, slowly circling, looking down.
func _move_drone(delta: float) -> void:
	if _swans.is_empty():
		return
	_orbit += delta * DRONE_ORBIT if delta < 1.0 else 0.0
	_focus = _focus.lerp(_pack_center(), 1.0 - exp(-2.0 * delta))
	var lead := _swans[0]
	var back := Vector3(sin(lead.motor.heading + _orbit), 0, cos(lead.motor.heading + _orbit))
	var target := _focus + back * DRONE_BACK + Vector3.UP * DRONE_HEIGHT
	_camera.position = _camera.position.lerp(target, 1.0 - exp(-1.5 * delta))
	_camera.look_at(_focus + Vector3.UP * 1.0)
