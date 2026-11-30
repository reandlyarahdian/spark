class_name CoachMark
extends Control

signal next_pressed
signal leave_pressed

enum Mode { READ, DO }

const DIM := Color(Palette.DARK, 0.62)
const SPOT_PAD := 6.0
const NOTE_GAP := 14.0
const NOTE_WIDTH := 340.0
const SCREEN_MARGIN := 10.0
const OUTLINE_WIDTH := 2.0
const PULSE_TIME := 1.1
const PASTE_TIME := 0.16
const PASTE_SCALE := 1.05
const TAPE_SIZE := Vector2(64, 16)
const KICKER := "HOW TO PLAY"

var mode := Mode.READ
var suspended := false:
	set(value):
		suspended = value
		_update_visible()

var _showing := false
var _targets: Array = []
var _extras: Array[Control] = []
var _spots: Array[Rect2] = []
var _note_at: Variant = null
var _clock := 0.0
var _tween: Tween

var _note := PanelContainer.new()
var _tape := ColorRect.new()
var _kicker := Label.new()
var _heading := Label.new()
var _body := RichTextLabel.new()
var _next_button := Button.new()
var _leave_button := Button.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	hide()

	var paper := StyleBoxFlat.new()
	paper.bg_color = Palette.SAND
	paper.border_color = Palette.BROWN
	paper.set_border_width_all(1)
	paper.shadow_color = Color(Palette.DARK, 0.45)
	paper.shadow_size = 8
	paper.shadow_offset = Vector2(2, 4)
	paper.content_margin_left = 18.0
	paper.content_margin_right = 18.0
	paper.content_margin_top = 16.0
	paper.content_margin_bottom = 12.0
	_note.add_theme_stylebox_override("panel", paper)
	_note.custom_minimum_size.x = NOTE_WIDTH
	_note.mouse_filter = MOUSE_FILTER_STOP
	add_child(_note)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_note.add_child(column)

	_kicker.text = KICKER
	_kicker.add_theme_font_override("font", Typeface.poster(Typeface.BUTTON_WEIGHT, Typeface.NARROW, 2))
	_kicker.add_theme_font_size_override("font_size", 12)
	_kicker.add_theme_color_override("font_color", Palette.TEXT_DIM)
	column.add_child(_kicker)

	_heading.theme_type_variation = &"Heading"
	_heading.add_theme_font_size_override("font_size", 22)
	_heading.add_theme_color_override("font_color", Palette.TEXT)
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_heading)

	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_theme_font_size_override("normal_font_size", 14)
	_body.add_theme_font_size_override("bold_font_size", 14)
	_body.add_theme_color_override("default_color", Palette.TEXT)
	column.add_child(_body)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	_leave_button.text = "Leave tutorial"
	_leave_button.flat = true
	_leave_button.focus_mode = FOCUS_NONE
	_leave_button.add_theme_font_size_override("font_size", 13)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_leave_button.add_theme_color_override(state, Palette.TEXT_DIM)
	_leave_button.pressed.connect(leave_pressed.emit)
	buttons.add_child(_leave_button)
	var push := Control.new()
	push.size_flags_horizontal = SIZE_EXPAND_FILL
	buttons.add_child(push)
	_next_button.custom_minimum_size = Vector2(96, 32)
	_next_button.pressed.connect(next_pressed.emit)
	buttons.add_child(_next_button)

	_tape.color = Color(Palette.SURFACE_STRONG, 0.85)
	_tape.size = TAPE_SIZE
	_tape.pivot_offset = TAPE_SIZE / 2.0
	_tape.rotation = -0.05
	_tape.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tape)


func show_note(target: Variant, heading: String, body: String, note_mode := Mode.READ,
		next_text := "Next", layout := {}) -> void:
	mode = note_mode
	_targets = target if target is Array else ([] if target == null else [target])
	_note_at = layout.get("at")
	_note.custom_minimum_size.x = layout.get("width", NOTE_WIDTH)
	_heading.text = heading
	_body.text = body
	_next_button.text = next_text
	_next_button.visible = mode == Mode.READ
	_leave_button.visible = not layout.get("last", false)
	_showing = true
	_clock = 0.0
	_update_visible()
	_update_spots()
	_note.reset_size()
	_note.modulate.a = 0.0
	_tape.modulate.a = 0.0
	_paste.call_deferred()
	if mode == Mode.READ:
		_next_button.grab_focus.call_deferred()
	else:
		get_viewport().gui_release_focus()


func clear() -> void:
	_showing = false
	_targets = []
	_spots = []
	_update_visible()


func is_showing() -> bool:
	return _showing


func set_extras(controls: Array) -> void:
	_extras.assign(controls)


func _paste() -> void:
	if not _showing:
		return
	_place_note()
	if _tween != null:
		_tween.kill()
	_note.pivot_offset = _note.size / 2.0
	_note.scale = Vector2.ONE * PASTE_SCALE
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_note, "scale", Vector2.ONE, PASTE_TIME)
	_tween.tween_property(_note, "modulate:a", 1.0, PASTE_TIME)
	_tween.tween_property(_tape, "modulate:a", 1.0, PASTE_TIME)


func _update_visible() -> void:
	visible = _showing and not suspended


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	_update_spots()
	_place_note()
	queue_redraw()


func _update_spots() -> void:
	_spots.clear()
	for target: Variant in _targets:
		var rect := _target_rect(target)
		if rect.has_area():
			_spots.append(rect.grow(SPOT_PAD))


func _target_rect(target: Variant) -> Rect2:
	var rect := Rect2()
	if target is Control:
		if not (target as Control).is_visible_in_tree():
			return Rect2()
		rect = (target as Control).get_global_rect()
	elif target is Rect2:
		rect = target
	elif target is Callable:
		rect = (target as Callable).call()
	rect.position -= global_position
	return rect


func _extra_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for extra in _extras:
		if is_instance_valid(extra) and extra.is_visible_in_tree():
			var rect := extra.get_global_rect()
			rect.position -= global_position
			rects.append(rect)
	return rects


func _place_note() -> void:
	var note_size := _note.get_combined_minimum_size()
	_note.size = note_size
	var area := Rect2(Vector2.ZERO, size).grow(-SCREEN_MARGIN)
	var pos := (size - note_size) / 2.0
	if _note_at is Vector2:
		pos = _note_at
	elif _note_at is Callable:
		pos = (_note_at as Callable).call(note_size)
	elif not _spots.is_empty():
		var spot: Rect2 = _spots[0]
		for other in _spots:
			spot = spot.merge(other)
		var centered_x := clampf(spot.get_center().x - note_size.x / 2.0, area.position.x, area.end.x - note_size.x)
		var centered_y := clampf(spot.get_center().y - note_size.y / 2.0, area.position.y, area.end.y - note_size.y)
		var room := {
			"below": area.end.y - spot.end.y - NOTE_GAP,
			"above": spot.position.y - NOTE_GAP - area.position.y,
			"right": area.end.x - spot.end.x - NOTE_GAP,
			"left": spot.position.x - NOTE_GAP - area.position.x,
		}
		var places := {
			"below": Vector2(centered_x, spot.end.y + NOTE_GAP),
			"above": Vector2(centered_x, spot.position.y - NOTE_GAP - note_size.y),
			"right": Vector2(spot.end.x + NOTE_GAP, centered_y),
			"left": Vector2(spot.position.x - NOTE_GAP - note_size.x, centered_y),
		}
		var needed := {"below": note_size.y, "above": note_size.y, "right": note_size.x, "left": note_size.x}
		var best := ""
		for side: String in places:
			if room[side] >= needed[side]:
				best = side
				break
		if best.is_empty():
			best = "below"
			for side: String in room:
				if room[side] - needed[side] > room[best] - needed[best]:
					best = side
		pos = places[best]
	pos.x = clampf(pos.x, area.position.x, maxf(area.end.x - note_size.x, area.position.x))
	pos.y = clampf(pos.y, area.position.y, maxf(area.end.y - note_size.y, area.position.y))
	_note.position = pos.round()
	_tape.position = (pos + Vector2(note_size.x / 2.0, 0.0) - TAPE_SIZE / 2.0).round()


func _draw() -> void:
	var holes := _spots.duplicate()
	holes.append_array(_extra_rects())
	_draw_dim_around(holes)
	if mode == Mode.DO:
		var pulse := 0.55 + 0.45 * cos(_clock * TAU / PULSE_TIME)
		for spot in _spots:
			draw_rect(spot, Color(Palette.SAND, pulse), false, OUTLINE_WIDTH)


func _draw_dim_around(holes: Array) -> void:
	var xs := [0.0, size.x]
	var ys := [0.0, size.y]
	for hole: Rect2 in holes:
		xs.append_array([clampf(hole.position.x, 0.0, size.x), clampf(hole.end.x, 0.0, size.x)])
		ys.append_array([clampf(hole.position.y, 0.0, size.y), clampf(hole.end.y, 0.0, size.y)])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var cell := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			if cell.size.x <= 0.0 or cell.size.y <= 0.0:
				continue
			var middle := cell.get_center()
			var open := false
			for hole: Rect2 in holes:
				if hole.has_point(middle):
					open = true
					break
			if not open:
				draw_rect(cell, DIM)


func _has_point(point: Vector2) -> bool:
	if mode == Mode.DO:
		for spot in _spots:
			if spot.has_point(point):
				return false
	return true
