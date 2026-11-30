class_name MapView
extends Control

signal location_clicked(id: int)
signal location_hovered(id: int)

const RADIUS := 18.0
const PICK_RADIUS := RADIUS + 8.0
const GAUGE_RADIUS := RADIUS + 5.0
const GAUGE_WIDTH := 3.0
const GAUGE_GAP := 0.24
const GAUGE_COLORS: Array[Color] = [Palette.ANGER, Palette.CONSCIOUSNESS, Palette.SURVEILLANCE]

const COLOR_ROAD := Palette.DUST
const COLOR_ROAD_OPEN := Palette.DARK
const COLOR_LOCATION := Palette.SURFACE_STRONG
const COLOR_OUTLINE := Color(Palette.BROWN, 0.6)
const COLOR_HOVER := Palette.BROWN
const COLOR_REACHABLE := Palette.DARK
const COLOR_TEXT := Color(Palette.TEXT, 0.9)
const COLOR_POPULATION := Palette.TEXT_DIM
const COLOR_TRACK := Color(Palette.BROWN, 0.35)
const SHEET_SIZE := Vector2(10, 13)
const SHEET_OFFSET := Vector2(RADIUS + 4.0, -RADIUS - 12.0)
const SHEET_STEP := Vector2(4, -3)
const SHEETS_MAX := 3
const FLAG_FOOT := Vector2(-RADIUS - 6.0, -RADIUS + 4.0)
const FLAG_POLE := 25.0
const FLAG_SIZE := Vector2(17, 12)
const EVENT_RING := RADIUS + 10.0
const EVENT_RING_WIDTH := 2.5
const WALK_TIME := 0.45
const COLOR_PATROL := Palette.SURVEILLANCE
const PATROL_OFFSET := Vector2(GAUGE_RADIUS + 13.0, 0.0)
const PATROL_STACK := Vector2(0, 18)
const COLOR_CHASER := Palette.ROSE
const DISTRICT_ICON_SCALE := 1.5
const COLOR_ICON_LIGHT := Palette.SAND
const COLOR_ICON_DARK := Palette.DARK
const DISTRICT_ICONS := {
	"elite": [
		[Vector2(-5.5, -2.5), Vector2(0, -5.5), Vector2(5.5, -2.5)],
		[Vector2(-4.6, -1.5), Vector2(-3.0, -1.5), Vector2(-3.0, 3.5), Vector2(-4.6, 3.5)],
		[Vector2(-0.8, -1.5), Vector2(0.8, -1.5), Vector2(0.8, 3.5), Vector2(-0.8, 3.5)],
		[Vector2(3.0, -1.5), Vector2(4.6, -1.5), Vector2(4.6, 3.5), Vector2(3.0, 3.5)],
		[Vector2(-5.5, 4.0), Vector2(5.5, 4.0), Vector2(5.5, 5.5), Vector2(-5.5, 5.5)],
	],
	"industrial": [
		[Vector2(-5.5, 5.5), Vector2(-5.5, -0.5), Vector2(-2.5, -3.0), Vector2(-2.5, -0.5),
				Vector2(0.5, -3.0), Vector2(0.5, -0.5), Vector2(2.5, -0.5), Vector2(2.5, -5.5),
				Vector2(4.8, -5.5), Vector2(4.8, 5.5)],
	],
	"slum": [
		[Vector2(-5.5, 5.5), Vector2(-5.5, 0.0), Vector2(-2.6, -3.0), Vector2(0.2, 0.0), Vector2(0.2, 5.5)],
		[Vector2(1.0, 5.5), Vector2(1.0, 1.0), Vector2(5.5, -0.5), Vector2(5.5, 5.5)],
	],
	"education": [
		[Vector2(-7.0, -2.2), Vector2(0, -4.8), Vector2(7.0, -2.2), Vector2(0, 0.4)],
		[Vector2(-3.4, 0.3), Vector2(0, 1.7), Vector2(3.4, 0.3), Vector2(3.4, 3.4), Vector2(0, 4.4), Vector2(-3.4, 3.4)],
		[Vector2(5.8, -2.0), Vector2(6.6, -2.0), Vector2(6.6, 2.6), Vector2(5.8, 2.6)],
		[Vector2(5.4, 2.4), Vector2(7.0, 2.4), Vector2(7.0, 4.4), Vector2(5.4, 4.4)],
	],
}
const ZOOM_MIN := 0.85

const CONTOUR_SHADER := preload("res://shaders/contour.gdshader")
const CONTOUR_INTERVAL := 0.05
const CONTOUR_WIDTH := 2.0
const COLOR_CONTOUR := Color(Palette.DUST, 0.3)
const TERRAIN_SEGMENTS_MAX := 160
const TERRAIN_TOWNS_MAX := 16
const RINGS_SHADER := preload("res://shaders/map_rings.gdshader")
const RINGS_MAX := 16
const COLOR_RIVER := Palette.WATER
const RIVER_WIDTH := Vector2(2.5, 5.0)
const TRIBUTARY_WIDTH := Vector2(1.8, 3.2)
const RIVER_PIECE := 6
const PICTURE_MAX := 4096.0

const FRAME_BAND := 16.0
const FRAME_OUTER_WIDTH := 2.5
const FRAME_INNER_WIDTH := 1.0
const GRID_CELL := 110.0
const GRID_TICK := 5.0
const COLOR_FRAME := Palette.BROWN
const COLOR_GRID_LABEL := Palette.TEXT_DIM

@export var margin_top_left := Vector2(80, 66)
@export var margin_bottom_right := Vector2(80, 138)
@export var show_rivers := true:
	set(value):
		show_rivers = value
		_pictures_stale = true

var zoom := 1.0:
	set(value):
		zoom = value
		_update_picture()
var morph_from := {}
var morph_delay := {}
var morph_duration := 1.0
var morph_clock := 0.0

var city: CityGraph:
	set(value):
		city = value
		if is_node_ready():
			_send_terrain()
var player_location := -1:
	set(value):
		if value == player_location:
			return
		if city != null and player_location >= 0 and value >= 0:
			_walk_from = _arrow_pos()
			_walk_from_id = player_location
			_walk_clock = 0.0
		player_location = value
var highlighted: Array = []
var marked := {}
var events := {}
var patrols: Array[Dictionary] = []
var patrol_clock := 1.0
var hovered := -1

var _picture := SubViewport.new()
var _picture_canvas := Picture.new()
var _band_cut := Layer.new()
var _frame_lines := Layer.new()
var _picture_sprite := Sprite2D.new()
var _picture_area := Rect2()
var _picture_key_drawn := 0
var _land := SubViewport.new()
var _land_lines := ColorRect.new()
var _land_rivers := Layer.new()
var _land_layer := Layer.new()
var _land_area := Rect2()
var _land_density := 1.0
var _rings := Layer.new()
var _pictures_stale := true
var _walk_from := Vector2.ZERO
var _walk_from_id := -1
var _walk_clock := WALK_TIME


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true

	var contour := ShaderMaterial.new()
	contour.shader = CONTOUR_SHADER
	contour.set_shader_parameter("interval", CONTOUR_INTERVAL)
	contour.set_shader_parameter("line_color", COLOR_CONTOUR)
	_land_lines.material = contour
	for viewport: SubViewport in [_land, _picture]:
		viewport.transparent_bg = true
		viewport.disable_3d = true
		viewport.gui_disable_input = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_land.add_child(_land_lines)
	_land_rivers.draw_with = _draw_rivers
	_land.add_child(_land_rivers)

	var premultiplied := CanvasItemMaterial.new()
	premultiplied.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_land_layer.material = premultiplied
	_land_layer.draw_with = _draw_land
	_picture_canvas.map = self
	_picture.add_child(_land)
	_picture.add_child(_land_layer)
	_picture.add_child(_picture_canvas)
	var clear_through := ShaderMaterial.new()
	clear_through.shader = Shader.new()
	clear_through.shader.code = "shader_type canvas_item;\nrender_mode blend_disabled;\n"
	_band_cut.material = clear_through
	_band_cut.draw_with = _cut_frame_band
	_frame_lines.draw_with = _draw_frame
	for layer: Layer in [_band_cut, _frame_lines]:
		_picture.add_child(layer)
	for control: Control in [_land_rivers, _land_layer, _picture_canvas, _band_cut, _frame_lines]:
		control.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_picture, false, INTERNAL_MODE_FRONT)

	_picture_sprite.material = premultiplied
	_picture_sprite.texture = _picture.get_texture()
	_picture_sprite.centered = false
	_picture_sprite.show_behind_parent = true
	add_child(_picture_sprite, false, INTERNAL_MODE_FRONT)

	var rings := ShaderMaterial.new()
	rings.shader = RINGS_SHADER
	rings.set_shader_parameter("radius", RADIUS)
	rings.set_shader_parameter("gauge_radius", GAUGE_RADIUS)
	rings.set_shader_parameter("gauge_width", GAUGE_WIDTH)
	rings.set_shader_parameter("gauge_gap", GAUGE_GAP)
	rings.set_shader_parameter("event_width", EVENT_RING_WIDTH)
	rings.set_shader_parameter("track_color", COLOR_TRACK)
	rings.set_shader_parameter("gauge_colors", PackedColorArray(GAUGE_COLORS))
	_rings.material = rings
	_rings.draw_with = _draw_rings
	_rings.mouse_filter = MOUSE_FILTER_IGNORE
	_rings.show_behind_parent = true
	add_child(_rings, false, INTERNAL_MODE_FRONT)

	get_viewport().size_changed.connect(func() -> void: _pictures_stale = true)
	_send_terrain()


func _process(delta: float) -> void:
	_walk_clock = minf(_walk_clock + delta, WALK_TIME)
	_update_picture()
	queue_redraw()
	_rings.queue_redraw()


func _walk_progress() -> float:
	return smoothstep(0.0, 1.0, _walk_clock / WALK_TIME)


func _arrow_pos() -> Vector2:
	var to := city.locations[player_location].pos
	if _walk_clock >= WALK_TIME:
		return to
	return _walk_from.lerp(to, _walk_progress())


func _player_ring(id: int) -> float:
	if id == player_location:
		return _walk_progress()
	if id == _walk_from_id:
		return 1.0 - _walk_progress()
	return 0.0


func to_screen(normalized: Vector2) -> Vector2:
	var center := size / 2.0
	return center + (_layout(normalized) - center) * zoom


func _layout(normalized: Vector2) -> Vector2:
	return margin_top_left + normalized * (size - margin_top_left - margin_bottom_right)


func shown_stats(loc: Location) -> Vector2:
	var live := Vector2(loc.consciousness, loc.anger)
	if not morph_from.has(loc.id):
		return live
	var t := clampf((morph_clock - morph_delay.get(loc.id, 0.0)) / morph_duration, 0.0, 1.0)
	return (morph_from[loc.id] as Vector2).lerp(live, t)


func location_at(point: Vector2) -> int:
	if city == null:
		return -1
	for loc in city.locations:
		if to_screen(loc.pos).distance_to(point) <= PICK_RADIUS:
			return loc.id
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hovered(location_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		location_clicked.emit(location_at(event.position))
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hovered(-1)
	elif what == NOTIFICATION_RESIZED:
		_pictures_stale = true


func _set_hovered(id: int) -> void:
	if id == hovered:
		return
	hovered = id
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if id >= 0 else CURSOR_ARROW
	location_hovered.emit(id)


func _send_terrain() -> void:
	_picture_sprite.visible = city != null
	if city == null:
		return
	var terrain := city.terrain
	var segments := terrain.valleys.duplicate()
	var heights := terrain.valley_heights.duplicate()
	if segments.size() > TERRAIN_SEGMENTS_MAX:
		push_warning("MapView: %d valley segments, the shader takes %d" % [segments.size(), TERRAIN_SEGMENTS_MAX])
	var towns := PackedVector3Array()
	for loc in city.locations:
		towns.append(Vector3(loc.pos.x * Balance.MAP_ASPECT, loc.pos.y, terrain.location_heights[loc.id]))

	var noise := RandomNumberGenerator.new()
	noise.seed = terrain.noise_seed
	var contour := _land_lines.material as ShaderMaterial
	contour.set_shader_parameter("segment_count", mini(segments.size(), TERRAIN_SEGMENTS_MAX))
	segments.resize(TERRAIN_SEGMENTS_MAX)
	heights.resize(TERRAIN_SEGMENTS_MAX)
	contour.set_shader_parameter("segments", segments)
	contour.set_shader_parameter("segment_heights", heights)
	contour.set_shader_parameter("town_count", mini(towns.size(), TERRAIN_TOWNS_MAX))
	towns.resize(TERRAIN_TOWNS_MAX)
	contour.set_shader_parameter("towns", towns)
	contour.set_shader_parameter("outward", terrain.outward())
	contour.set_shader_parameter("noise_offset", Vector2(noise.randf_range(-100, 100), noise.randf_range(-100, 100)))
	contour.set_shader_parameter("map_aspect", Balance.MAP_ASPECT)
	_pictures_stale = true


func _update_picture() -> void:
	if city == null or not is_node_ready() or size.x < 1.0 or size.y < 1.0:
		return
	var key := _picture_key()
	if _pictures_stale:
		_pictures_stale = false
		_lay_out_pictures()
	elif key == _picture_key_drawn:
		return
	_picture_key_drawn = key
	_land_layer.queue_redraw()
	_picture_canvas.queue_redraw()
	_band_cut.queue_redraw()
	_frame_lines.queue_redraw()
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE


func _picture_key() -> int:
	var key := [size, zoom, highlighted, marked, player_location, margin_top_left, margin_bottom_right]
	for loc in city.locations:
		key.append_array([loc.population, loc.influence])
	return hash(key)


func _lay_out_pictures() -> void:
	var screen_xform := get_viewport().get_final_transform() * get_global_transform_with_canvas()

	var span := size / ZOOM_MIN
	var land := _fit_picture(Rect2(size / 2.0 - span / 2.0, span), screen_xform)
	_land_area = land.area
	_land_density = land.density
	_land_rivers.queue_redraw()
	var contour := _land_lines.material as ShaderMaterial
	contour.set_shader_parameter("area_origin", _land_area.position)
	contour.set_shader_parameter("area_size", _land_area.size)
	contour.set_shader_parameter("layout_origin", margin_top_left)
	contour.set_shader_parameter("layout_size", size - margin_top_left - margin_bottom_right)
	contour.set_shader_parameter("line_width", CONTOUR_WIDTH * land.density / screen_xform.get_scale().x)
	_land.size = Vector2i(land.pixels)
	_land_lines.size = land.pixels
	_land.render_target_update_mode = SubViewport.UPDATE_ONCE

	var picture := _fit_picture(Rect2(Vector2.ZERO, size), screen_xform)
	_picture_area = picture.area
	_picture.size = Vector2i(picture.pixels)
	_picture.canvas_transform = Transform2D(0.0, Vector2.ONE * picture.density, 0.0,
			-_picture_area.position * picture.density)
	_picture.oversampling_override = picture.density
	_picture_sprite.position = _picture_area.position
	_picture_sprite.scale = Vector2.ONE / picture.density


func _fit_picture(rect: Rect2, screen_xform: Transform2D) -> Dictionary:
	var screen_scale := screen_xform.get_scale().x
	var density := screen_scale * minf(1.0, PICTURE_MAX / maxf(rect.size.x, rect.size.y) / screen_scale)
	var pixels := ((rect.size * density).ceil() + Vector2.ONE).clampf(1.0, PICTURE_MAX)
	var corner := (screen_xform * rect.position).floor()
	return {
		area = Rect2(screen_xform.affine_inverse() * corner, pixels / density),
		pixels = pixels,
		density = density,
	}


func _draw() -> void:
	if city == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	draw_set_transform(size / 2.0 * (1.0 - zoom), 0.0, Vector2(zoom, zoom))
	for loc in city.locations:
		if events.has(loc.id):
			_draw_event_flag(self, _layout(loc.pos), events[loc.id], t)
	_draw_patrols(self)
	if player_location >= 0:
		_draw_player_arrow(self, t)


func _draw_picture(c: CanvasItem) -> void:
	if city == null:
		return
	c.draw_set_transform(size / 2.0 * (1.0 - zoom), 0.0, Vector2(zoom, zoom))
	for road in city.roads:
		var from := _layout(city.locations[road.x].pos)
		var to := _layout(city.locations[road.y].pos)
		var open := (road.x == player_location and road.y in highlighted) \
				or (road.y == player_location and road.x in highlighted)
		c.draw_line(from, to, COLOR_ROAD_OPEN if open else COLOR_ROAD, 3.0 if open else 2.0, true)
	for loc in city.locations:
		c.draw_circle(_layout(loc.pos), RADIUS, influence_color(loc.influence), true, -1.0, true)
	for loc in city.locations:
		_draw_district_icon(c, loc.district_type, _layout(loc.pos), icon_color(influence_color(loc.influence)))
	for loc in city.locations:
		_draw_sheets(c, loc)
	for loc in city.locations:
		_draw_label(c, loc)


func _draw_land(c: CanvasItem) -> void:
	if city == null:
		return
	c.draw_set_transform(size / 2.0 * (1.0 - zoom), 0.0, Vector2(zoom, zoom))
	c.draw_texture_rect(_land.get_texture(), _land_area, false)


func _draw_rivers(c: CanvasItem) -> void:
	if city == null or not show_rivers:
		return
	c.draw_set_transform(-_land_area.position * _land_density, 0.0, Vector2.ONE * _land_density)
	for r in city.terrain.rivers.size():
		_draw_river(c, city.terrain.rivers[r], RIVER_WIDTH if r == 0 else TRIBUTARY_WIDTH)


func _cut_frame_band(c: CanvasItem) -> void:
	var clear := Color(0, 0, 0, 0)
	var band := FRAME_BAND
	var inner := Rect2(Vector2(band, band), size - Vector2(band, band) * 2.0)
	c.draw_rect(Rect2(0, 0, size.x, band), clear)
	c.draw_rect(Rect2(0, inner.end.y, size.x, band), clear)
	c.draw_rect(Rect2(0, band, band, inner.size.y), clear)
	c.draw_rect(Rect2(inner.end.x, band, band, inner.size.y), clear)


func _draw_frame(c: CanvasItem) -> void:
	var band := FRAME_BAND
	var inner := Rect2(Vector2(band, band), size - Vector2(band, band) * 2.0)
	c.draw_rect(Rect2(Vector2.ZERO, size).grow(-FRAME_OUTER_WIDTH / 2.0), COLOR_FRAME, false, FRAME_OUTER_WIDTH)
	c.draw_rect(inner, COLOR_FRAME, false, FRAME_INNER_WIDTH)

	var columns := maxi(1, roundi(inner.size.x / GRID_CELL))
	var rows := maxi(1, roundi(inner.size.y / GRID_CELL))
	var cell := inner.size / Vector2(columns, rows)
	for i in range(1, columns):
		var x := inner.position.x + cell.x * i
		c.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.position.y - GRID_TICK), COLOR_FRAME, 1.0)
		c.draw_line(Vector2(x, inner.end.y), Vector2(x, inner.end.y + GRID_TICK), COLOR_FRAME, 1.0)
	for j in range(1, rows):
		var y := inner.position.y + cell.y * j
		c.draw_line(Vector2(inner.position.x, y), Vector2(inner.position.x - GRID_TICK, y), COLOR_FRAME, 1.0)
		c.draw_line(Vector2(inner.end.x, y), Vector2(inner.end.x + GRID_TICK, y), COLOR_FRAME, 1.0)

	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size() - 5
	for i in columns:
		_draw_centered(c, font, font_size, String.chr(65 + i),
				Vector2(inner.position.x + cell.x * (i + 0.5), band / 2.0))
	for j in rows:
		_draw_centered(c, font, font_size, str(j + 1),
				Vector2(inner.end.x + band / 2.0, inner.position.y + cell.y * (j + 0.5)))


func _draw_centered(c: CanvasItem, font: Font, font_size: int, text: String, center: Vector2) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	c.draw_string(font, Vector2(center.x - text_size.x / 2.0, baseline), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_GRID_LABEL)


func _draw_river(c: CanvasItem, river: PackedVector2Array, width: Vector2) -> void:
	var points := PackedVector2Array()
	for p in river:
		points.append(_layout(p))
	var last := points.size() - 1
	for start in range(0, last, RIVER_PIECE):
		var piece := points.slice(start, mini(start + RIVER_PIECE, last) + 1)
		c.draw_polyline(piece, COLOR_RIVER, lerpf(width.x, width.y, float(start) / last), true)


static func influence_color(influence: float) -> Color:
	var t := clampf(influence / Balance.STAT_MAX, 0.0, 1.0)
	if t < 0.5:
		return Palette.GOVERNMENT.lerp(COLOR_LOCATION, t * 2.0)
	return COLOR_LOCATION.lerp(Palette.INFLUENCE, t * 2.0 - 1.0)


func _draw_sheets(c: CanvasItem, loc: Location) -> void:
	var center := _layout(loc.pos)
	var sheets := mini(marked.get(loc.id, 0), SHEETS_MAX)
	for i in range(sheets - 1, -1, -1):
		var sheet := Rect2(center + SHEET_OFFSET + SHEET_STEP * i, SHEET_SIZE)
		c.draw_rect(sheet, Palette.SAND)
		c.draw_rect(sheet, Palette.DARK, false, 1.5)
		c.draw_line(sheet.position + Vector2(2.5, 4), sheet.position + Vector2(SHEET_SIZE.x - 2.5, 4), Palette.ROSE, 1.5)


func _draw_label(c: CanvasItem, loc: Location) -> void:
	var center := _layout(loc.pos)
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size() - 3
	var label_top := center.y + GAUGE_RADIUS + GAUGE_WIDTH / 2.0 + 3.0
	var text_width := font.get_string_size(loc.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	c.draw_string(font, Vector2(center.x - text_width / 2.0, label_top + font.get_ascent(font_size)),
			loc.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)

	var pop_top := label_top + font.get_height(font_size)
	var pop_size := font_size - 3
	var pop_text := population_short(loc.population)
	var pop_width := font.get_string_size(pop_text, HORIZONTAL_ALIGNMENT_LEFT, -1, pop_size).x
	c.draw_string(font, Vector2(center.x - pop_width / 2.0, pop_top + font.get_ascent(pop_size)),
			pop_text, HORIZONTAL_ALIGNMENT_LEFT, -1, pop_size, COLOR_POPULATION)


func _draw_district_icon(c: CanvasItem, district_type: String, at: Vector2, color: Color) -> void:
	var shapes: Array = DISTRICT_ICONS[district_type]
	for shape: Array in shapes:
		var points := PackedVector2Array()
		for point: Vector2 in shape:
			points.append(at + point * DISTRICT_ICON_SCALE)
		_fill_polygon(c, points, color)


static func icon_color(fill: Color) -> Color:
	return COLOR_ICON_LIGHT if fill.get_luminance() < 0.5 else COLOR_ICON_DARK


static func _fill_polygon(c: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	var corners := Geometry2D.triangulate_polygon(points)
	if corners.is_empty():
		c.draw_colored_polygon(points, color)
		return
	var colors := PackedColorArray([color])
	var no_uvs := PackedVector2Array()
	for i in range(0, corners.size(), 3):
		c.draw_primitive(PackedVector2Array([points[corners[i]], points[corners[i + 1]], points[corners[i + 2]]]),
				colors, no_uvs)


static func _stroke_closed(c: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	var lines := PackedVector2Array()
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var reach := (b - a).normalized() * width / 2.0
		lines.append(a - reach)
		lines.append(b + reach)
	c.draw_multiline(lines, color, width, true)


func _draw_rings(c: CanvasItem) -> void:
	if city == null:
		return
	_update_rings(Time.get_ticks_msec() / 1000.0)
	var reach := Vector2.ONE * (maxf(GAUGE_RADIUS + GAUGE_WIDTH, EVENT_RING + 2.0 + EVENT_RING_WIDTH) + 2.0) * zoom
	var white := PackedColorArray([Color.WHITE])
	for i in mini(city.locations.size(), RINGS_MAX):
		var center := to_screen(city.locations[i].pos)
		var index := Vector2(i + 0.5, 0.0)
		c.draw_primitive(PackedVector2Array([center - reach, center + Vector2(reach.x, -reach.y),
				center + reach, center + Vector2(-reach.x, reach.y)]), white,
				PackedVector2Array([index, index, index, index]))


func _update_rings(t: float) -> void:
	var count := mini(city.locations.size(), RINGS_MAX)
	var centers := PackedVector2Array()
	var gauges := PackedVector3Array()
	var outline_colors := PackedColorArray()
	var outline_widths := PackedFloat32Array()
	var event_colors := PackedColorArray()
	var event_radii := PackedFloat32Array()
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	for i in count:
		var loc := city.locations[i]
		centers.append(to_screen(loc.pos))
		var stats := shown_stats(loc)
		gauges.append(Vector3(_gauge_share(stats.y), _gauge_share(stats.x), _gauge_share(loc.surveillance)))
		var outline := _outline(loc.id, t)
		outline_colors.append(outline[0])
		outline_widths.append(outline[1])
		if events.has(loc.id):
			event_colors.append(Color(events[loc.id], 0.4 + 0.5 * pulse))
			event_radii.append(EVENT_RING + 2.0 * pulse)
		else:
			event_colors.append(Color(0, 0, 0, 0))
			event_radii.append(0.0)
	centers.resize(RINGS_MAX)
	gauges.resize(RINGS_MAX)
	outline_colors.resize(RINGS_MAX)
	outline_widths.resize(RINGS_MAX)
	event_colors.resize(RINGS_MAX)
	event_radii.resize(RINGS_MAX)

	var rings := _rings.material as ShaderMaterial
	rings.set_shader_parameter("zoom", zoom)
	rings.set_shader_parameter("centers", centers)
	rings.set_shader_parameter("gauges", gauges)
	rings.set_shader_parameter("outline_colors", outline_colors)
	rings.set_shader_parameter("outline_widths", outline_widths)
	rings.set_shader_parameter("event_colors", event_colors)
	rings.set_shader_parameter("event_radii", event_radii)


static func _gauge_share(value: float) -> float:
	return clampf(value / Balance.STAT_MAX, 0.0, 1.0) if value >= 0.5 else 0.0


func _outline(id: int, t: float) -> Array:
	var outline := COLOR_OUTLINE
	var width := 1.5
	if id in highlighted:
		outline = COLOR_REACHABLE
		outline.a = 0.55 + 0.45 * sin(t * 5.0)
		width = 3.0
	var player := _player_ring(id)
	if player > 0.0:
		outline = outline.lerp(Palette.PLAYER, player)
		width = lerpf(width, 3.0, player)
	if id == hovered:
		outline = COLOR_HOVER
		width = 3.0
	return [outline, width]


static func population_short(population: int) -> String:
	if population % 1000 == 0:
		return "%dk" % (population / 1000)
	return "%.1fk" % (population / 1000.0)


func _draw_event_flag(c: CanvasItem, center: Vector2, color: Color, t: float) -> void:
	var foot := center + FLAG_FOOT
	var top := foot + Vector2(0, -FLAG_POLE)
	var wave := 1.5 * sin(t * 6.0)
	_fill_polygon(c, PackedVector2Array([
		top,
		top + Vector2(-FLAG_SIZE.x, FLAG_SIZE.y / 2.0 + wave),
		top + Vector2(0, FLAG_SIZE.y),
	]), color)
	c.draw_line(foot, top + Vector2(0, -1), Palette.DARK, 2.0, true)


func _draw_patrols(c: CanvasItem) -> void:
	var slide := smoothstep(0.0, 1.0, patrol_clock)
	var stacked := {}
	var centers := PackedVector2Array()
	var shields: Array[PackedVector2Array] = []
	for patrol: Dictionary in patrols:
		var below: int = stacked.get(patrol["at"], 0)
		stacked[patrol["at"]] = below + 1
		var pos: Vector2 = city.locations[patrol["from"]].pos.lerp(city.locations[patrol["at"]].pos, slide)
		var center := _layout(pos) + PATROL_OFFSET + PATROL_STACK * below
		centers.append(center)
		shields.append(PackedVector2Array([
			center + Vector2(-7, -8), center + Vector2(7, -8), center + Vector2(7, 1.5),
			center + Vector2(0, 9), center + Vector2(-7, 1.5),
		]))
	for i in patrols.size():
		if patrols[i]["chasing"]:
			var halo := PackedVector2Array()
			for point in shields[i]:
				halo.append(centers[i] + (point - centers[i]) * 1.55)
			_fill_polygon(c, halo, COLOR_CHASER)
		_fill_polygon(c, shields[i], COLOR_PATROL)
	for shield in shields:
		_stroke_closed(c, shield, Palette.DARK, 1.5)
	for center in centers:
		var star := PackedVector2Array()
		for i in 10:
			var radius := 3.6 if i % 2 == 0 else 1.5
			star.append(center + Vector2(0, -0.5) + Vector2.from_angle(-PI / 2.0 + PI / 5.0 * i) * radius)
		_fill_polygon(c, star, Palette.SAND)


func _draw_player_arrow(c: CanvasItem, t: float) -> void:
	var tip := _layout(_arrow_pos()) + Vector2(0, -RADIUS - 10.0 - 4.0 * absf(sin(t * 3.0)))
	_fill_polygon(c, PackedVector2Array([
		tip, tip + Vector2(-9, -14), tip + Vector2(9, -14),
	]), Palette.PLAYER)


class Picture extends Control:
	var map: MapView

	func _draw() -> void:
		map._draw_picture(self)


class Layer extends Control:
	var draw_with: Callable

	func _draw() -> void:
		draw_with.call(self)
