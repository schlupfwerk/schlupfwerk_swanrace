class_name DemoRace
extends Node3D
## Home screen background: a race of random AI swans seen from a drone, on a
## random map. Every MAP_TIME seconds it moves to another random map (never the
## same one twice in a row), starting somewhere along it.
##
## Each map is built inside its own stage node (scenery, sky and sun come with
## the map) and freed whole on the next change. Building a map's scenery takes
## from 0.1 to 4 s (more on a phone), so the next map is built on a worker
## thread (Background) while the current one shows. Putting a whole stage and
## its swans in the tree at once froze the screen for 0.1 to 0.8 s, so the next
## map goes in hidden and paused, a few nodes per frame; the change only shows
## it. If it is not ready in time, the current map runs on. Until the first map
## is ready the home shows just the sky. The map only changes while the demo is
## on screen.

## A map came on screen; `name_key` is its translation key.
signal map_changed(name_key: String)

const MAP_TIME := 20.0
## Maps the first round picks from: they build in 1 to 2 s on a Galaxy S23
## (Tokyo, Rio and the Great Wall took 21 to 26 s there, about 1 s on a PC).
const FIRST_MAPS: Array[String] = ["sidereal_circuit", "andes"]
## Time per frame spent putting the next map in the tree (at least one step).
const STAGING_BUDGET_USEC := 4000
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
## Scenery of the next map still to put in its stage, then its swans to make.
var _queue: Array[Node] = []
var _spawns: Array[Callable] = []
## Its sky and sun, which only go in at the change (one of each at a time).
var _sky: Array[Node] = []
var _next_swans: Array[Swan] = []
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
	_look_at_waiting_sky()
	_prepare_next()


## Until the first map is ready (a few seconds on a phone), the drone looks a
## little above the horizon, turning slowly: blue sky and the sun, not the
## brown lower half of the sky.
func _look_at_waiting_sky() -> void:
	var ahead := Vector3(sin(_orbit), 0.2, -cos(_orbit))
	_camera.look_at(_camera.position + ahead)


func make_current() -> void:
	_camera.make_current()


func _process(delta: float) -> void:
	_timer -= delta
	if not _next.is_empty():
		if not (_queue.is_empty() and _spawns.is_empty()):
			_stage_some()
		elif _timer <= 0.0 and _camera.current:
			_show_next()
	TrackRules.push_apart(_swans)
	_move_drone(delta)


## Map name of the one on show (translation key), empty before the first.
func map_name_key() -> String:
	return "" if _map_id.is_empty() else String(Maps.LIST[Maps.index_of(_map_id)].name)


## Starts building another random map (never the one on show) off the main
## thread. The stage stays out of the scene tree until _show_next.
func _prepare_next() -> void:
	if _building:
		return
	_building = true
	var choices: Array[String] = []
	if _map_id.is_empty():
		# The first one from the maps that build fast on a phone, so the race
		# shows in a second or two (the busiest maps take 20 s or more there).
		choices.assign(FIRST_MAPS)
	else:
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
			demo._begin_staging(id, stage, track)).call_deferred())


## Takes a built stage: empties it into the queue, puts it in the tree hidden
## and paused, and queues its swans after the scenery.
func _begin_staging(id: String, stage: Node3D, track: RefCounted) -> void:
	_next = {"id": id, "stage": stage, "track": track}
	for child in stage.get_children():
		stage.remove_child(child)
		if child is WorldEnvironment or child is DirectionalLight3D:
			_sky.append(child)
		else:
			_queue.append(child)
	stage.visible = false
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(stage)
	_next_swans.clear()
	if track is CourseTrack:
		_spawn_on_course(track)
	else:
		_spawn_on_island(track)


## Puts some of the queued scenery in the next stage, within this frame's
## budget, then makes its swans, one per frame (each takes about 10 ms).
func _stage_some() -> void:
	if _queue.is_empty():
		_spawns.pop_front().call()
		return
	var stage: Node3D = _next.stage
	var start := Time.get_ticks_usec()
	while not _queue.is_empty():
		stage.add_child(_queue.pop_front())
		if Time.get_ticks_usec() - start >= STAGING_BUDGET_USEC:
			return


## Shows the staged map (freeing the old one) and starts preparing the one after.
func _show_next() -> void:
	_timer = MAP_TIME
	if _stage:
		# Out of the tree now, so there is never a second sky or sun.
		remove_child(_stage)
		_stage.queue_free()
	if _waiting_sky:
		remove_child(_waiting_sky)
		_waiting_sky.queue_free()
		_waiting_sky = null
	_map_id = _next.id
	_stage = _next.stage
	_track = _next.track
	_next = {}
	for node in _sky:
		_stage.add_child(node)
	_sky.clear()
	_stage.visible = true
	_stage.process_mode = Node.PROCESS_MODE_INHERIT
	_swans = _next_swans.duplicate()
	_focus = _pack_center()
	_orbit = _rng.randf_range(-0.6, 0.6)
	_move_drone(10.0)
	map_changed.emit(map_name_key())
	_prepare_next()


## Frees what was waiting to go in the tree when the home closes.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for node in _queue + _sky:
			node.free()
		_queue.clear()
		_sky.clear()
		_spawns.clear()


func _spawn_on_island(track: IslandTrack) -> void:
	# Start somewhere around the lap, so each round shows another stretch.
	var start := _rng.randf_range(0.0, IslandTrack.LAP_LENGTH)
	var used := []
	for slot in RACERS:
		_spawns.append(func() -> void:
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
			_add_swan(swan))


func _spawn_on_course(track: CourseTrack) -> void:
	# Loops: anywhere around the lap. Point to point: anywhere with room ahead.
	var start := _rng.randf_range(0.0, track.length)
	if not track.looped:
		var first := track.start_distance + RACERS / 2 * GRID_ROW
		start = _rng.randf_range(first, maxf(first, track.length - COURSE_RUNWAY))
	var used := []
	for slot in RACERS:
		_spawns.append(func() -> void:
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
			_add_swan(swan))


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
	var stage: Node3D = _next.stage
	stage.add_child(swan)
	var footprints := Footprints.new()
	footprints.swan = swan
	stage.add_child(footprints)
	_next_swans.append(swan)


## Left or right of the middle, by grid slot.
static func _side(slot: int) -> float:
	return (-1.0 if slot % 2 == 0 else 1.0) * GRID_SIDE


## The middle of the pack, at the height of the ground under it: motor.position
## only has the height above the ground, and courses climb and drop a lot.
func _pack_center() -> Vector3:
	var sum := Vector3.ZERO
	for swan in _swans:
		sum += swan.motor.position + Vector3.UP * swan.ground_y
	return sum / maxf(_swans.size(), 1)


## High above and behind the pack, slowly circling, looking down.
func _move_drone(delta: float) -> void:
	if _swans.is_empty():
		if _map_id.is_empty():
			_orbit += delta * DRONE_ORBIT if delta < 1.0 else 0.0
			_look_at_waiting_sky()
		return
	_orbit += delta * DRONE_ORBIT if delta < 1.0 else 0.0
	_focus = _focus.lerp(_pack_center(), 1.0 - exp(-2.0 * delta))
	var lead := _swans[0]
	var back := Vector3(sin(lead.motor.heading + _orbit), 0, cos(lead.motor.heading + _orbit))
	var target := _focus + back * DRONE_BACK + Vector3.UP * DRONE_HEIGHT
	_camera.position = _camera.position.lerp(target, 1.0 - exp(-1.5 * delta))
	_camera.look_at(_focus + Vector3.UP * 1.0)
