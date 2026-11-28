class_name CloseButton
extends Button
## The X at the top right of a menu panel: closes it, the same as Back
## (B/Circle, Esc or the Android back button). Drawn with lines, not a font
## glyph, so it looks the same on every platform. Mouse and touch only: a
## controller or keyboard already has Back, so the X never takes the focus.

const SIZE := 44.0
const LINE_WIDTH := 4.0


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	focus_mode = Control.FOCUS_NONE
	tooltip_text = tr("CLOSE")


func _draw() -> void:
	var color := UiTheme.FOCUS_COLOR if is_hovered() or button_pressed else Color.WHITE
	var inset := size.x * 0.3
	var a := Vector2(inset, inset)
	var b := size - Vector2(inset, inset)
	draw_line(a, b, color, LINE_WIDTH, true)
	draw_line(Vector2(b.x, a.y), Vector2(a.x, b.y), color, LINE_WIDTH, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		queue_redraw()
