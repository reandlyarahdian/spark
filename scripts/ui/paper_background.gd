class_name PaperBackground
extends ColorRect

const SHADER := preload("res://shaders/paper.gdshader")
const PICTURE_MAX := 4096.0

@export var quiet_area: Control
@export var page_below: Control

var _print := SubViewport.new()
var _sheet := ColorRect.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var copy := ShaderMaterial.new()
	copy.shader = SHADER
	copy.set_shader_parameter("paper", Palette.BACKGROUND)
	copy.set_shader_parameter("ink", Palette.DARK)
	copy.set_shader_parameter("seed", randf() * 100.0)
	_sheet.material = copy
	_print.disable_3d = true
	_print.gui_disable_input = true
	_print.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_print.add_child(_sheet)
	add_child(_print, false, INTERNAL_MODE_FRONT)

	resized.connect(_reprint)
	for other in [quiet_area, page_below]:
		if other != null:
			other.resized.connect(_reprint)
	get_viewport().size_changed.connect(_reprint)
	_reprint.call_deferred()


func _draw() -> void:
	draw_texture_rect(_print.get_texture(), Rect2(Vector2.ZERO, size), false)


func _reprint() -> void:
	if not is_inside_tree() or size.x < 1.0 or size.y < 1.0:
		return
	var copy := _sheet.material as ShaderMaterial
	copy.set_shader_parameter("size_px", size)
	var top := 0.0
	if page_below != null:
		top = page_below.get_global_rect().end.y - get_global_rect().position.y
	copy.set_shader_parameter("page_rect", Vector4(0.0, top, size.x, size.y - top))
	if quiet_area != null:
		var rect := quiet_area.get_global_rect()
		rect.position -= get_global_rect().position
		copy.set_shader_parameter("quiet_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))

	var screen_scale := (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().x
	var density := minf(screen_scale, PICTURE_MAX / maxf(size.x, size.y))
	var pixels := (size * density).ceil().clampf(1.0, PICTURE_MAX)
	_print.size = Vector2i(pixels)
	_sheet.size = pixels
	_print.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
