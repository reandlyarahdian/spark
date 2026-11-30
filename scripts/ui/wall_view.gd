class_name WallView
extends Control

const WALL_COLOR := Palette.DUST
const GRIME_SHADER := preload("res://shaders/wall_grime.gdshader")
const SCRAP_SPACING := 130.0
const POSTER_ZONE := 0.17

@export var old_posters := 0

var _seed := randi()
var _grime := ColorRect.new()
var _scraps: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var grime := ShaderMaterial.new()
	grime.shader = GRIME_SHADER
	grime.set_shader_parameter("seed", float(_seed % 1000) / 10.0)
	_grime.material = grime
	_grime.mouse_filter = MOUSE_FILTER_IGNORE
	_grime.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_grime)
	resized.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	(_grime.material as ShaderMaterial).set_shader_parameter("size_px", size)
	_build_scraps(rng)
	queue_redraw()


func _build_scraps(rng: RandomNumberGenerator) -> void:
	_scraps.clear()
	var tries := 0
	while _scraps.size() < old_posters and tries < 400:
		tries += 1
		var at := Vector2(rng.randf_range(-40.0, size.x + 40.0), rng.randf_range(-20.0, size.y + 20.0))
		if absf(at.x / maxf(size.x, 1.0) - 0.5) < POSTER_ZONE:
			continue
		if _scraps.any(func(other: Dictionary) -> bool: return other["pos"].distance_to(at) < SCRAP_SPACING):
			continue
		_scraps.append(_make_scrap(rng, at))


func _make_scrap(rng: RandomNumberGenerator, at: Vector2) -> Dictionary:
	var handbill := rng.randf() < 0.3
	var sheet := Vector2(rng.randf_range(120, 180), rng.randf_range(90, 150)) if handbill \
			else Vector2(rng.randf_range(160, 260), rng.randf_range(220, 340))
	var half := sheet / 2.0
	var paper := _ragged_rect(rng, Rect2(-half, sheet), 2.0)
	if rng.randf() < 0.75:
		var through := Vector2(rng.randf_range(-0.3, 0.3) * sheet.x, rng.randf_range(-0.2, 0.35) * sheet.y)
		var angle := rng.randf_range(-0.45, 0.45)
		if rng.randf() < 0.25:
			angle += PI / 2.0 * (1.0 if rng.randf() < 0.5 else -1.0)
		paper = _largest(Geometry2D.intersect_polygons(paper,
				_torn_side(rng, through, Vector2.from_angle(angle), sheet.length())))
	var fade := rng.randf_range(0.3, 0.6)
	var color := Palette.SAND.lerp(Palette.BROWN, fade)
	if rng.randf() < 0.2:
		color = Palette.ROSE.lerp(Palette.BROWN, fade * 0.8)
	var ink_alpha := rng.randf_range(0.3, 0.55) * (1.0 - fade * 0.6)
	var ink: Array = []
	for block in _layout(rng, Rect2(-half, sheet), handbill):
		var block_color: Color = block[1]
		block_color.a = ink_alpha
		for piece in Geometry2D.intersect_polygons(paper, _rect_polygon(block[0])):
			ink.append([piece, block_color])
	return {"pos": at, "angle": rng.randf_range(-0.12, 0.12), "paper": paper,
			"color": color, "ink": ink}


func _layout(rng: RandomNumberGenerator, sheet: Rect2, handbill: bool) -> Array:
	var blocks: Array = []
	var margin := sheet.size.x * 0.1
	var x := sheet.position.x + margin
	var width := sheet.size.x - margin * 2.0
	var y := sheet.position.y + margin
	var ink := Palette.ROSE if rng.randf() < 0.35 else Palette.DARK
	if not handbill and rng.randf() < 0.55:
		var band := sheet.size.y * rng.randf_range(0.18, 0.3)
		blocks.append([Rect2(x, y, width, band), ink])
		y += band + margin * 0.8
	else:
		for line in rng.randi_range(1, 3):
			var height := rng.randf_range(16, 26)
			blocks.append([Rect2(x, y, width * rng.randf_range(0.55, 1.0), height), ink])
			y += height + 7.0
		y += margin * 0.5
	var line_height := rng.randf_range(4.0, 6.5)
	while y < sheet.end.y - margin:
		blocks.append([Rect2(x, y, width * rng.randf_range(0.4, 1.0), line_height), Palette.DARK])
		y += line_height * rng.randf_range(1.9, 2.4)
		if rng.randf() < 0.12:
			y += line_height * 2.0
	return blocks


func _ragged_rect(rng: RandomNumberGenerator, rect: Rect2, jitter: float) -> PackedVector2Array:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]
	var points := PackedVector2Array()
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var normal := (to - from).orthogonal().normalized()
		var steps := maxi(1, int(from.distance_to(to) / 6.0))
		for s in steps:
			points.append(from.lerp(to, float(s) / steps) + normal * rng.randf_range(-jitter, jitter))
	return points


func _torn_side(rng: RandomNumberGenerator, through: Vector2, along: Vector2, reach: float) -> PackedVector2Array:
	var keep := -along.orthogonal()
	var points := PackedVector2Array()
	var t := -reach
	while t < reach:
		points.append(through + along * t + keep * rng.randf_range(-8.0, 8.0))
		t += rng.randf_range(3.0, 8.0)
	points.append(through + along * reach + keep * reach * 2.0)
	points.append(through - along * reach + keep * reach * 2.0)
	return points


func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)])


func _largest(polygons: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area := -1.0
	for polygon in polygons:
		var area := _area(polygon)
		if area > best_area:
			best_area = area
			best = polygon
	return best


func _area(polygon: PackedVector2Array) -> float:
	var sum := 0.0
	for i in polygon.size():
		sum += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return absf(sum) / 2.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WALL_COLOR)

	for scrap in _scraps:
		var paper: PackedVector2Array = scrap["paper"]
		if paper.size() < 3:
			continue
		draw_set_transform(scrap["pos"], scrap["angle"])
		draw_colored_polygon(paper, scrap["color"])
		for piece in scrap["ink"]:
			draw_colored_polygon(piece[0], piece[1])
	draw_set_transform(Vector2.ZERO)
