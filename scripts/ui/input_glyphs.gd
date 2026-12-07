extends Node
## Autoload "InputGlyphs": remembers the last input device used, so the UI
## can show matching button names (keyboard, Xbox or PlayStation) or the
## touch controls. Phones start on touch. Also turns the Android back button
## into "ui_cancel", so it goes back in the game instead of closing it.

signal changed

enum Kind { KEYBOARD, XBOX, PLAYSTATION, TOUCH }

const PLAYSTATION_TAGS := ["ps3", "ps4", "ps5", "dualsense", "dualshock", "playstation", "sony"]

## Keys a phone sends by itself (volume, back, menu, media).
const PHONE_KEYS := [KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_BACK, KEY_MENU, KEY_HOMEPAGE,
		KEY_MEDIAPLAY, KEY_MEDIASTOP, KEY_MEDIANEXT, KEY_MEDIAPREVIOUS, KEY_UNKNOWN]

var kind := Kind.KEYBOARD
var _mobile := OS.has_feature("mobile")
## On the keyboard, true when the player steers with the arrows (not WASD).
var arrows := false


func _ready() -> void:
	if _mobile:
		kind = Kind.TOUCH


func _input(event: InputEvent) -> void:
	var new_kind := kind
	if event is InputEventKey and event.pressed:
		# On a phone, the volume and system keys come as keys too: not a keyboard.
		if _mobile and (event as InputEventKey).keycode in PHONE_KEYS:
			return
		new_kind = Kind.KEYBOARD
		var key: Key = event.physical_keycode
		if key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and not arrows:
			arrows = true
			changed.emit()
		elif key in [KEY_W, KEY_A, KEY_S, KEY_D] and arrows:
			arrows = false
			changed.emit()
	elif event is InputEventMouseButton and event.pressed:
		# A touch also arrives as an emulated mouse click: that one is still touch
		# (and on a phone every click is, whatever device it says).
		if event.device != InputEvent.DEVICE_ID_EMULATION and not _mobile:
			new_kind = Kind.KEYBOARD
	elif event is InputEventScreenTouch:
		new_kind = Kind.TOUCH
	elif event is InputEventJoypadButton and event.pressed:
		new_kind = _pad_kind(event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		new_kind = _pad_kind(event.device)
	if new_kind != kind:
		kind = new_kind
		changed.emit()


func menu_hint() -> String:
	return tr("HINT_MENU_" + _suffix())


func wardrobe_hint() -> String:
	return tr("HINT_WARDROBE_" + _suffix())


func tabs_hint() -> String:
	return tr("HINT_TABS_" + _suffix())


func _suffix() -> String:
	match kind:
		Kind.XBOX:
			return "XBOX"
		Kind.PLAYSTATION:
			return "PLAYSTATION"
		Kind.TOUCH:
			return "TOUCH"
		_:
			return "KEYBOARD"


## Android back button: the same as Esc / B / Circle.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var back := InputEventAction.new()
		back.action = &"ui_cancel"
		back.pressed = true
		Input.parse_input_event(back)
		var release := InputEventAction.new()
		release.action = &"ui_cancel"
		Input.parse_input_event(release)


## True when the on-screen controls should show.
func touch() -> bool:
	return kind == Kind.TOUCH


static func _pad_kind(device: int) -> Kind:
	var pad_name := Input.get_joy_name(device).to_lower()
	for tag: String in PLAYSTATION_TAGS:
		if pad_name.contains(tag):
			return Kind.PLAYSTATION
	return Kind.XBOX
