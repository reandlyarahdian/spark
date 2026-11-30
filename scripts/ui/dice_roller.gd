class_name DiceRoller
extends Control

signal finished

const ENTRY_TIME := 0.4
const FADE_TIME := 0.2
const HOLD_TIME := 1.1
const SKIP_SPEED := 4.0
const SIM_BUDGET_USEC := 6000
const HIT_SOUND := "dice"
const HIT_GAP := 0.07
const REVEAL_SOUND := "city_number"

const CAMERA_POSITION := Vector3(0.0, 12.5, 7.0)
const CAMERA_TARGET := Vector3(0.0, 0.0, -0.4)
const CAMERA_FOV := 36.0

const BACKDROP := Color(Palette.DARK, 0.8)
const INK := Palette.SAND
const BAD := Color("#c98b8b")
const GOOD := Color("#9db48f")
const CELL := Vector2(30, 30)
const CELL_GAP := 4.0

enum State { IDLE, ENTRY, ROLLING, HOLD }

var _state := State.IDLE
var _speed := 1.0
var _hold_cut := false
var _sim: DiceSim
var _roll: Dice.Roll
var _color := INK
var _time := 0.0
var _next_hit := 0
var _last_hit := -1.0
var _reveal := 0.0
var _rng := RandomNumberGenerator.new()

var _backdrop: ColorRect
var _viewport: SubViewport
var _dice: Array[MeshInstance3D] = []
var _shadows: Array[MeshInstance3D] = []
var _heading: Label
var _rule: Label
var _strip: Control
var _chance: Label
var _total: Label
var _verdict: Label

static var _mesh: ArrayMesh


func _ready() -> void:
	_rng.randomize()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	hide()

	_backdrop = ColorRect.new()
	_backdrop.color = BACKDROP
	_backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var view := SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(view)
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(_viewport)
	_build_table()

	var top := _column(0.07)
	_heading = _label(top, 15, Color(INK, 0.75), Typeface.poster(Typeface.BUTTON_WEIGHT, Typeface.NARROW, 2))
	_rule = _label(top, 36, INK, Typeface.poster())
	var strip_box := CenterContainer.new()
	top.add_child(strip_box)
	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(11 * CELL.x + 10 * CELL_GAP, CELL.y + 10.0)
	_strip.draw.connect(_draw_strip)
	strip_box.add_child(_strip)
	_chance = _label(top, 14, Color(INK, 0.7), null)

	var bottom := _column(0.74)
	_total = _label(bottom, 64, INK, Typeface.poster())
	_verdict = _label(bottom, 30, INK, Typeface.poster())
	for label in [_total, _verdict]:
		label.resized.connect(func() -> void: label.pivot_offset = label.size / 2.0)


func is_busy() -> bool:
	return _state != State.IDLE


func wait() -> void:
	while is_busy():
		await finished


func throw(roll: Dice.Roll, heading: String, outcome: String, hit_text: String, miss_text: String,
		good: bool, speed := 1.0) -> void:
	await wait()
	_state = State.ENTRY
	_roll = roll
	_speed = speed
	_hold_cut = false
	_color = GOOD if good else BAD
	_heading.text = heading.to_upper()
	_rule.text = "%s on %s" % [outcome, roll.rule()]
	_chance.text = "%d%% chance · two dice" % roundi(roll.chance() * 100.0)
	_total.text = str(roll.total())
	_total.add_theme_color_override("font_color", _color if roll.hit else INK)
	_verdict.text = hit_text if roll.hit else miss_text
	_verdict.add_theme_color_override("font_color", _color if roll.hit else INK)
	for label in [_total, _verdict]:
		label.modulate.a = 0.0
	_reveal = 0.0
	_strip.queue_redraw()
	for node in _dice + _shadows:
		node.hide()
	_sim = DiceSim.start(roll.faces, _rng)

	show()
	grab_focus()
	modulate.a = 0.0
	_fade(1.0)
	var entry := ENTRY_TIME
	while entry > 0.0 or not _sim.done:
		if not _sim.done:
			_sim.advance(SIM_BUDGET_USEC)
		await get_tree().process_frame
		entry -= get_process_delta_time() * _speed

	_state = State.ROLLING
	_time = 0.0
	_next_hit = 0
	_last_hit = -1.0
	for node in _dice + _shadows:
		node.show()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	while _time < _sim.duration:
		_pose()
		await get_tree().process_frame
		_time += get_process_delta_time() * _speed
	_time = _sim.duration
	_pose()

	_state = State.HOLD
	Sfx.play(REVEAL_SOUND)
	var pop := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.set_speed_scale(_speed)
	for label in [_total, _verdict]:
		label.scale = Vector2.ONE * 1.4
		pop.tween_property(label, "modulate:a", 1.0, 0.12)
		pop.tween_property(label, "scale", Vector2.ONE, 0.3)
	pop.tween_method(_set_reveal, 0.0, 1.0, 0.3)
	var hold := HOLD_TIME
	while hold > 0.0 and not _hold_cut:
		await get_tree().process_frame
		hold -= get_process_delta_time() * _speed

	await _fade(0.0)
	release_focus()
	hide()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_state = State.IDLE
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept")
	if pressed:
		if _state == State.HOLD:
			_hold_cut = true
		else:
			_speed = maxf(_speed, SKIP_SPEED)
	if event is InputEventMouseButton or event is InputEventKey:
		accept_event()


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.set_speed_scale(_speed)
	tween.tween_property(self, "modulate:a", to, FADE_TIME)
	await tween.finished


func _set_reveal(value: float) -> void:
	_reveal = value
	_strip.queue_redraw()


func _pose() -> void:
	for i in _dice.size():
		var pose := _sim.pose(i, _time)
		_dice[i].transform = pose
		var height := maxf(pose.origin.y - DiceSim.HALF, 0.0)
		var shadow := _shadows[i]
		shadow.position = Vector3(pose.origin.x + height * 0.12, 0.01, pose.origin.z + height * 0.08)
		shadow.scale = Vector3.ONE * (1.0 + height * 0.1)
		shadow.transparency = clampf(height / 7.0, 0.0, 0.85)
	while _next_hit < _sim.hits.size() and _sim.hits[_next_hit].x <= _time:
		var hit := _sim.hits[_next_hit]
		_next_hit += 1
		if Sfx.SOUNDS.has(HIT_SOUND) and hit.x - _last_hit >= HIT_GAP:
			_last_hit = hit.x
			Sfx.play(HIT_SOUND, clampf(0.85 + hit.y * 0.02, 0.85, 1.15))


func _draw_strip() -> void:
	if _roll == null:
		return
	var font := get_theme_default_font()
	var font_size := 14
	for total in range(Dice.LOWEST, Dice.HIGHEST + 1):
		var rect := Rect2(Vector2((total - Dice.LOWEST) * (CELL.x + CELL_GAP), 5.0), CELL)
		var inside := total <= _roll.target if _roll.low else total >= _roll.target
		if inside:
			_strip.draw_rect(rect, _color)
		else:
			_strip.draw_rect(rect, Color(INK, 0.4), false, 1.5)
		var text := str(total)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := rect.get_center() + Vector2(-width / 2.0, font.get_ascent(font_size) / 2.0 - 2.0)
		_strip.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				Palette.DARK if inside else INK)
		if _reveal > 0.0 and total == _roll.total():
			_strip.draw_rect(rect.grow(2.0 + 6.0 * (1.0 - _reveal)), Color(INK, _reveal), false, 3.0)


func _column(from_top: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.anchor_left = 0.0
	column.anchor_right = 1.0
	column.anchor_top = from_top
	column.anchor_bottom = from_top
	return column


func _label(parent: Control, font_size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if font != null:
		label.add_theme_font_override("font", font)
	parent.add_child(label)
	return label


func _build_table() -> void:
	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	camera.transform = Transform3D(Basis.looking_at(CAMERA_TARGET - CAMERA_POSITION, Vector3.UP), CAMERA_POSITION)
	_viewport.add_child(camera)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-58.0, -30.0, 0.0)
	light.light_energy = 0.9
	_viewport.add_child(light)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.97, 0.92)
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	_viewport.add_child(world)

	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/die.gdshader")
	material.set_shader_parameter("body_color", Palette.SAND)
	material.set_shader_parameter("shade_color", Palette.BROWN)
	material.set_shader_parameter("pip_color", Palette.DARK)
	var shadow_material := StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.albedo_color = Palette.DARK
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.55))
	gradient.set_color(1, Color(1, 1, 1, 0.0))
	var blob := GradientTexture2D.new()
	blob.gradient = gradient
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	shadow_material.albedo_texture = blob
	var shadow_mesh := PlaneMesh.new()
	shadow_mesh.size = Vector2(1.9, 1.9)

	for i in Dice.COUNT:
		var shadow := MeshInstance3D.new()
		shadow.mesh = shadow_mesh
		shadow.material_override = shadow_material
		_viewport.add_child(shadow)
		_shadows.append(shadow)
	for i in Dice.COUNT:
		var die := MeshInstance3D.new()
		die.mesh = _die_mesh()
		die.material_override = material
		_viewport.add_child(die)
		_dice.append(die)


static func _die_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var half := DiceSim.HALF
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: int in DiceSim.FACE_NORMALS:
		var normal: Vector3 = DiceSim.FACE_NORMALS[face]
		var u := (Vector3.UP if absf(normal.y) < 0.5 else Vector3.RIGHT).cross(normal)
		var v := normal.cross(u)
		for corner in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			tool.set_normal(normal)
			tool.set_uv(Vector2((corner.x + 1.0) / 2.0, (1.0 - corner.y) / 2.0))
			tool.set_uv2(Vector2(face, 0.0))
			tool.add_vertex((normal + u * corner.x + v * corner.y) * half)
	_mesh = tool.commit()
	return _mesh
