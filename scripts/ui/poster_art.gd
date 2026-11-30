class_name PosterArt
extends Control

const SLAB_AT := Vector2(205, 150)
const SLAB_ANGLE := -24.0
const SLAB_FROM := -260.0
const SLAB_TO := 260.0
const SLAB_HALF_FROM := 28.0
const SLAB_HALF_TO := 64.0
const TITLE_AT := 8.0
const SLIVER := [Vector2(-150, 74), Vector2(260, 80), Vector2(260, 92)]

const TITLE := "SPARK"
const TITLE_SIZE := 88
const TITLE_SPACING := 6

const BEHIND := [
	["rose", [Vector2(48, -10), Vector2(262, 330), Vector2(440, 236)]],
]
const SHARDS := [
	["rose", [Vector2(14, 58), Vector2(46, 82), Vector2(10, 98)]],
	["dark", [Vector2(58, 128), Vector2(74, 112), Vector2(80, 138)]],
	["rose", [Vector2(320, 16), Vector2(342, 6), Vector2(334, 30)]],
	["dark", [Vector2(22, 162), Vector2(34, 150), Vector2(38, 168)]],
	["dark", [Vector2(400, 300), Vector2(400, 380), Vector2(356, 300)]],
	["rose", [Vector2(0, 446), Vector2(0, 570), Vector2(104, 570)]],
]

var _title_font := Typeface.poster(Typeface.HEADING_WEIGHT, Typeface.NARROW, TITLE_SPACING)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	_fill_all(BEHIND)

	var slab := Transform2D(deg_to_rad(SLAB_ANGLE), SLAB_AT)
	_fill(slab * PackedVector2Array([
		Vector2(SLAB_FROM, -SLAB_HALF_FROM), Vector2(SLAB_TO, -SLAB_HALF_TO),
		Vector2(SLAB_TO, SLAB_HALF_TO), Vector2(SLAB_FROM, SLAB_HALF_FROM),
	]), Palette.DARK)
	_fill(slab * PackedVector2Array(SLIVER), Palette.DARK)
	draw_set_transform_matrix(slab)
	var width := _title_font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	width -= TITLE_SPACING
	var cap_height := _title_font.get_ascent(TITLE_SIZE) * 0.68
	draw_string(_title_font, Vector2(TITLE_AT - width / 2.0, cap_height / 2.0), TITLE,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Palette.SAND)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	_fill_all(SHARDS)


func _fill_all(shapes: Array) -> void:
	for shape: Array in shapes:
		_fill(shape[1], Palette.ROSE if shape[0] == "rose" else Palette.DARK)


func _fill(points: Variant, colour: Color) -> void:
	var sheet := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array(points), sheet):
		draw_colored_polygon(piece, colour)
