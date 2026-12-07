class_name RaceSetup
extends RefCounted
## What the next race uses. A custom race takes the Race tab's choices (saved in
## Settings) and the selected character (Profile). A quick race draws its own:
## a random map, a random swan and 4 to 8 rivals (4 on weak phones), one lap on
## circuits. The draw stays in memory only, so the custom choices are never
## overwritten; "race again" repeats the same quick race.

const QUICK_RIVALS := Vector2i(4, 8)
## Lite mode (weak phones): every swan costs ~130 draw calls.
const LITE_QUICK_RIVALS := Vector2i(4, 4)

static var quick := false
static var _map := ""
static var _racers := 1
static var _look: SwanLook


## Draws a quick race and returns its scene. Never the same map twice in a row.
static func start_quick() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ids: Array[String] = []
	for entry: Dictionary in Maps.LIST:
		if entry.id != _map or Maps.LIST.size() == 1:
			ids.append(entry.id)
	_map = ids[rng.randi_range(0, ids.size() - 1)]
	var rivals := LITE_QUICK_RIVALS if Settings.lite() else QUICK_RIVALS
	_racers = 1 + rng.randi_range(rivals.x, rivals.y)
	_look = BotLooks.make(rng, Profile.look, [])
	quick = true
	return Maps.scene(_map)


## Back to the Race tab's choices.
static func start_custom() -> String:
	quick = false
	return Maps.scene(Settings.map)


static func map() -> String:
	return _map if quick else Settings.map


## Laps on circuits (courses ignore it): a quick race is a single lap.
static func laps() -> int:
	return 1 if quick else Settings.laps


## The player plus the bots.
static func racers() -> int:
	return _racers if quick else Settings.racers


static func player_look() -> SwanLook:
	return _look if quick else Profile.look
