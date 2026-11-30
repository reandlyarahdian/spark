class_name SceneWipe
extends CanvasLayer

const WIPE_SHADER := preload("res://shaders/dither_wipe.gdshader")
const FADE_SHADER := preload("res://shaders/dither_fade.gdshader")
const LAYER := 1025

const COVER_TIME := 0.45
const REVEAL_TIME := 0.45
const TITLE_FADE_TIME := 0.25
const TITLE_TIME := 0.9
const HOLD_TIME := 0.2
const PIXEL_SIZE := 4
const MATRIX_LEVEL := 2
const ANGLE := 45.0
const TITLE_SIZE := 72
const TITLE_SPACING := 8
const SUBTITLE_SIZE := 18

var busy := false
var _wipe := ShaderMaterial.new()
var _fade := ShaderMaterial.new()
var _cover := ColorRect.new()
var _title_box := VBoxContainer.new()
var _title := Label.new()
var _subtitle := Label.new()
var _skip := false
var _title_up := false


func _ready() -> void:
	layer = LAYER
	_wipe.shader = WIPE_SHADER
	_wipe.set_shader_parameter("cover_color", Palette.DARK)
	_wipe.set_shader_parameter("matrix_level", MATRIX_LEVEL)
	_wipe.set_shader_parameter("angle", ANGLE)
	_cover.material = _wipe
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.hide()
	add_child(_cover)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_fade.shader = FADE_SHADER
	_fade.set_shader_parameter("matrix_level", MATRIX_LEVEL)
	_title_box.material = _fade
	_title_box.add_theme_constant_override("separation", 6)
	_title_box.hide()
	center.add_child(_title_box)
	for label in [_title, _subtitle]:
		label.use_parent_material = true
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_box.add_child(label)
	_title.add_theme_font_size_override("font_size", TITLE_SIZE)
	_title.add_theme_color_override("font_color", Palette.SAND)
	_title.add_theme_font_override("font", Typeface.poster(Typeface.HEADING_WEIGHT, Typeface.NARROW, TITLE_SPACING))
	_subtitle.add_theme_font_size_override("font_size", SUBTITLE_SIZE)
	_subtitle.add_theme_color_override("font_color", Color(Palette.SAND, 0.65))


func change_scene(path: String, title: String, subtitle: String, backwards := false,
		on_covered := Callable()) -> void:
	if busy:
		return
	_begin(backwards)
	_set_progress(0.0)
	await _sweep(COVER_TIME)
	if on_covered.is_valid():
		on_covered.call()
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _show_title(title, subtitle)
	await _reveal()


func open(title: String, subtitle: String) -> void:
	if busy:
		return
	_begin(false)
	_set_progress(1.0)
	await _show_title(title, subtitle)
	await _reveal()


func interlude(title: String, subtitle: String, on_covered := Callable(),
		title_time := TITLE_TIME) -> void:
	if busy:
		if on_covered.is_valid():
			on_covered.call()
		return
	_begin(false)
	_set_progress(0.0)
	await _sweep(COVER_TIME)
	if on_covered.is_valid():
		on_covered.call()
	await _show_title(title, subtitle, title_time)
	await _reveal()


func _input(event: InputEvent) -> void:
	if not _title_up:
		return
	if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		_skip = true
		get_viewport().set_input_as_handled()


func _begin(backwards: bool) -> void:
	busy = true
	var scale := get_viewport().get_stretch_transform().get_scale().x
	var cell := maxi(1, roundi(PIXEL_SIZE * scale))
	_wipe.set_shader_parameter("cell_px", cell)
	_fade.set_shader_parameter("cell_px", cell)
	_wipe.set_shader_parameter("backwards", backwards)
	var size := get_viewport().get_visible_rect().size
	_wipe.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_wipe.set_shader_parameter("revealing", false)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_cover.show()


func _show_title(title: String, subtitle: String, title_time := TITLE_TIME) -> void:
	if title.is_empty():
		await get_tree().create_timer(HOLD_TIME).timeout
		return
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
	_set_fade(0.0)
	_title_box.show()
	_skip = false
	_title_up = true
	await _tween(_set_fade, 0.0, 1.0, TITLE_FADE_TIME)
	var shown := 0.0
	while shown < title_time and not _skip:
		await get_tree().process_frame
		shown += get_process_delta_time()
	await _tween(_set_fade, 1.0, 0.0, TITLE_FADE_TIME)
	_title_up = false
	_title_box.hide()


func _reveal() -> void:
	_wipe.set_shader_parameter("revealing", true)
	_set_progress(0.0)
	await _sweep(REVEAL_TIME)
	_cover.hide()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false


func _sweep(duration: float) -> void:
	await _tween(_set_progress, 0.0, 1.0, duration)


func _tween(setter: Callable, from: float, to: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(setter, from, to, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


func _set_progress(value: float) -> void:
	_wipe.set_shader_parameter("progress", value)


func _set_fade(value: float) -> void:
	_fade.set_shader_parameter("amount", value)
