class_name Terrain
extends RefCounted

const VIEW_ASPECT := 3.5

const SLOPE := 0.12
const RIVER_SLOPE := 0.1
const MOUTH_BEYOND := 0.7
const MOUTH_JITTER := 0.15
const TRIBUTARIES_MAX := 2
const TRIBUTARY_MIN_LENGTH := 0.4
const SIDE_VALLEY_MAX := 0.35

const RIVER_CLEARANCE := 0.135
const RIVER_LABEL_DROP := 0.12
const RIVER_BANK := 0.165
const RIVER_SOURCE_LENGTH := 0.15
const RIVER_JOIN_AHEAD := 0.1
const RIVER_JOIN_OPENING := 0.15
const BANK_DIRECTIONS := 8

const GRID_CELL := 0.03
const GRID_MARGIN := 0.04
const GRID_MARGIN_COST := 3.0
const GRID_TOWN_BAND := 0.08
const GRID_TOWN_COST := 0.6
const GRID_ROAD_GAP := 0.06
const GRID_ROAD_COST := 4.0

const RIVER_STEP := 0.012
const RIVER_TURN_RADIUS := 0.12
const RIVER_LOOKAHEAD := 0.12
const RIVER_DODGE_MARGIN := 0.025
const RIVER_MEANDER := 0.3
const RIVER_MEANDER_LENGTH := 0.8
const RIVER_SMOOTHING := 6
const VALLEY_PIECE := 0.14

var noise_seed := 0
var outlet_side: Side = SIDE_BOTTOM
var mouth := Vector2.ZERO
var location_heights := PackedFloat32Array()
var rivers: Array[PackedVector2Array] = []
var river_heights: Array[PackedFloat32Array] = []
var valleys := PackedVector4Array()
var valley_heights := PackedVector2Array()

var _centres := PackedVector2Array()
var _keepouts := PackedVector4Array()
var _river_points: Array[PackedVector2Array] = []
var _river_cells := {}
var _road_distance: Array[float] = []
var _outlet := 0
var _grid: AStarGrid2D
var _grid_origin := Vector2.ZERO


static func generate(city: CityGraph, seed_value: int) -> Terrain:
	var terrain := Terrain.new()
	terrain.noise_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	terrain.outlet_side = rng.randi_range(0, 3) as Side
	for loc in city.locations:
		var c := _view(loc.pos)
		terrain._centres.append(c)
		terrain._keepouts.append(Vector4(c.x, c.y, c.x, c.y + RIVER_LABEL_DROP))
	terrain._drain_roads(city, rng)
	terrain._build_grid(city)
	terrain._lay_rivers(rng)
	terrain._settle_heights(city)
	for river in terrain._river_points:
		var shown := PackedVector2Array()
		for p in river:
			shown.append(_location(p))
		terrain.rivers.append(shown)
	terrain._grid = null
	return terrain


func outward() -> Vector2:
	match outlet_side:
		SIDE_LEFT: return Vector2.LEFT
		SIDE_RIGHT: return Vector2.RIGHT
		SIDE_TOP: return Vector2.UP
	return Vector2.DOWN


func _drain_roads(city: CityGraph, rng: RandomNumberGenerator) -> void:
	var locs := city.locations
	var out := outward()
	for loc in locs:
		if _edge_distance(loc.pos) < _edge_distance(locs[_outlet].pos):
			_outlet = loc.id
	var from: Vector2 = locs[_outlet].pos
	mouth = from + out * (_edge_distance(from) + MOUTH_BEYOND) \
			+ Vector2(-out.y, out.x) * rng.randf_range(-MOUTH_JITTER, MOUTH_JITTER)

	var n := locs.size()
	_road_distance.resize(n)
	_road_distance.fill(INF)
	var done: Array[bool] = []
	done.resize(n)
	done.fill(false)
	_road_distance[_outlet] = _map_distance(_centres[_outlet], _view(mouth))
	for _i in n:
		var u := -1
		for v in n:
			if not done[v] and (u < 0 or _road_distance[v] < _road_distance[u]):
				u = v
		done[u] = true
		for v in locs[u].neighbors:
			var through := _road_distance[u] + _map_distance(_centres[u], _centres[v])
			if through < _road_distance[v]:
				_road_distance[v] = through


func _lay_rivers(rng: RandomNumberGenerator) -> void:
	var source := 0
	for i in _road_distance.size():
		if _road_distance[i] > _road_distance[source]:
			source = i
	if not _add_river(source, _view(mouth), false, rng):
		return

	var tried := {}
	while _river_points.size() <= TRIBUTARIES_MAX:
		var best := -1
		var best_distance := TRIBUTARY_MIN_LENGTH
		for i in _centres.size():
			var distance := _nearest_river_point(_centres[i]).z
			if not tried.has(i) and distance >= best_distance:
				best = i
				best_distance = distance
		if best < 0:
			break
		var near := _nearest_river_point(_centres[best])
		var river := _river_points[int(near.x)]
		var k := _downstream_index(river, int(near.y), RIVER_JOIN_AHEAD)
		while k < river.size() - 1 and _keepout_distance(river[k]) < RIVER_CLEARANCE + GRID_MARGIN:
			k += 1
		if not _add_river(best, river[k], true, rng):
			tried[best] = true


func _add_river(source: int, goal: Vector2, joins: bool, rng: RandomNumberGenerator) -> bool:
	var lifted := _lift_costs(goal, RIVER_JOIN_OPENING) if joins else {}
	var route := _plan_route(source, goal)
	for cell: Vector2i in lifted:
		_grid.set_point_weight_scale(cell, lifted[cell])
	if route.is_empty():
		return false
	var result := _follow(route, route[1] - route[0], goal, joins, rng.randf() * TAU)
	var points: PackedVector2Array = result.points
	var join: Vector2i = result.join

	var last := points.size() - 1
	for _pass in RIVER_SMOOTHING:
		var smoothed := points.duplicate()
		for k in range(1, last):
			smoothed[k] = _clear_of(points[k].lerp((points[k - 1] + points[k + 1]) * 0.5, 0.5))
		points = smoothed

	var end_height := 0.0 if join.x < 0 else river_heights[join.x][join.y]
	var heights := PackedFloat32Array()
	heights.resize(points.size())
	var remaining := 0.0
	heights[last] = end_height
	for k in range(last - 1, -1, -1):
		remaining += _map_distance(points[k], points[k + 1])
		heights[k] = end_height + RIVER_SLOPE * remaining

	var r := _river_points.size()
	_river_points.append(points)
	river_heights.append(heights)
	for k in points.size():
		var cell := _cell(points[k])
		if not _river_cells.has(cell):
			_river_cells[cell] = []
		_river_cells[cell].append(Vector2i(r, k))
		if k > 0:
			_paint_band(points[k - 1], points[k], GRID_ROAD_GAP, GRID_ROAD_COST)
	return true


func _plan_route(source: int, goal: Vector2) -> PackedVector2Array:
	var c := _centres[source]
	var best := PackedVector2Array()
	var best_length := INF
	for i in BANK_DIRECTIONS:
		var bank := c + Vector2.RIGHT.rotated(TAU * i / BANK_DIRECTIONS) * RIVER_BANK
		if _grid.is_point_solid(_cell(bank)):
			continue
		var way := _route_between(bank, goal)
		if not way.is_empty() and _route_length(way) < best_length:
			best = way
			best_length = _route_length(way)
	if best.is_empty():
		return PackedVector2Array()
	var setting_off := (best[mini(4, best.size() - 1)] - best[0]).normalized()
	var route := PackedVector2Array()
	for length: float in [RIVER_SOURCE_LENGTH, RIVER_SOURCE_LENGTH / 2.0]:
		var spring := best[0] - setting_off * length
		if _keepout_distance(spring) >= RIVER_CLEARANCE:
			route.append(spring)
			break
	route.append_array(best)
	return route


static func _route_length(route: PackedVector2Array) -> float:
	var length := 0.0
	for i in route.size() - 1:
		length += route[i].distance_to(route[i + 1])
	return length


func _route_between(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := _cell(a)
	var to := _cell(b)
	_grid.set_point_solid(from, false)
	_grid.set_point_solid(to, false)
	var cells := _grid.get_id_path(from, to)
	if cells.is_empty():
		return PackedVector2Array()
	var route := PackedVector2Array([a])
	for i in range(1, cells.size() - 1):
		route.append(_cell_centre(cells[i]))
	route.append(b)
	return route


func _follow(route: PackedVector2Array, heading: Vector2, goal: Vector2, joins: bool,
		phase: float) -> Dictionary:
	var route_length := _route_length(route)
	var max_turn := RIVER_STEP / RIVER_TURN_RADIUS
	var points := PackedVector2Array([route[0]])
	var p := route[0]
	var h := heading.normalized()
	var next := 0
	var travelled := 0.0
	while travelled < route_length * 2.0 + 1.0:
		while next < route.size() - 1 and p.distance_to(route[next]) < RIVER_LOOKAHEAD:
			next += 1
		var desired := (route[next] - p).normalized().rotated(
				RIVER_MEANDER * sin(TAU * travelled / RIVER_MEANDER_LENGTH + phase))
		desired += _dodge(p, h)
		h = h.rotated(clampf(h.angle_to(desired), -max_turn, max_turn))
		var stepped := _clear_of(p + h * RIVER_STEP)
		if joins:
			var meet := _crossing(p, stepped)
			if not meet.is_empty():
				points.append(meet.point)
				return {"points": points, "join": meet.join}
		elif next == route.size() - 1 and stepped.distance_to(goal) < RIVER_STEP * 1.5:
			points.append(goal)
			return {"points": points, "join": Vector2i(-1, -1)}
		p = stepped
		points.append(p)
		travelled += RIVER_STEP

	points.append_array(route.slice(next))
	if not joins:
		return {"points": points, "join": Vector2i(-1, -1)}
	var near := _nearest_river_point(goal)
	return {"points": points, "join": Vector2i(int(near.x), int(near.y))}


func _crossing(a: Vector2, b: Vector2) -> Dictionary:
	var centre := _cell(b)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for hit: Vector2i in _river_cells.get(centre + Vector2i(dx, dy), []):
				var river := _river_points[hit.x]
				for k in range(maxi(hit.y - 1, 0), mini(hit.y + 1, river.size() - 1)):
					var meet: Variant = Geometry2D.segment_intersects_segment(a, b, river[k], river[k + 1])
					if meet != null:
						return {"point": meet, "join": Vector2i(hit.x, k + 1)}
	return {}


func _dodge(p: Vector2, h: Vector2) -> Vector2:
	var push := Vector2.ZERO
	var normal := Vector2(-h.y, h.x)
	var reach := RIVER_CLEARANCE + RIVER_DODGE_MARGIN
	for keepout in _keepouts:
		var a := Vector2(keepout.x, keepout.y)
		var b := Vector2(keepout.z, keepout.w)
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > RIVER_LOOKAHEAD + reach:
			continue
		for ahead: float in [RIVER_LOOKAHEAD / 2.0, RIVER_LOOKAHEAD]:
			var probe := p + h * ahead
			var away := probe - Geometry2D.get_closest_point_to_segment(probe, a, b)
			var d := away.length()
			if d >= reach:
				continue
			var sideways := away.dot(normal)
			push += normal * (signf(sideways) if absf(sideways) > 1e-4 else 1.0) * (1.0 - d / reach) * 2.0
	return push


static func _downstream_index(river: PackedVector2Array, k: int, distance: float) -> int:
	var travelled := 0.0
	while k < river.size() - 1 and travelled < distance:
		travelled += river[k].distance_to(river[k + 1])
		k += 1
	return k


func _nearest_river_point(p: Vector2) -> Vector3:
	var best := Vector3(0, 0, INF)
	for r in _river_points.size():
		var river := _river_points[r]
		for k in river.size():
			var d := p.distance_squared_to(river[k])
			if d < best.z:
				best = Vector3(r, k, d)
	best.z = sqrt(best.z)
	return best


func _build_grid(city: CityGraph) -> void:
	var low := Vector2(-MOUTH_BEYOND * VIEW_ASPECT, -MOUTH_BEYOND) - Vector2.ONE * RIVER_SOURCE_LENGTH
	var high := Vector2((1.0 + MOUTH_BEYOND) * VIEW_ASPECT, 1.0 + MOUTH_BEYOND) + Vector2.ONE * RIVER_SOURCE_LENGTH
	_grid_origin = low
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i(((high - low) / GRID_CELL).ceil()))
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_grid.update()

	var margin := RIVER_CLEARANCE + GRID_MARGIN
	var band := margin + GRID_TOWN_BAND
	for pass_walls: bool in [false, true]:
		for keepout in _keepouts:
			var a := Vector2(keepout.x, keepout.y)
			var b := Vector2(keepout.z, keepout.w)
			var corner := _cell(Vector2(a.x - band, a.y - band))
			var far := _cell(Vector2(b.x + band, b.y + band))
			for x in range(corner.x, far.x + 1):
				for y in range(corner.y, far.y + 1):
					var cell := Vector2i(x, y)
					var centre := _cell_centre(cell)
					var d := centre.distance_to(Geometry2D.get_closest_point_to_segment(centre, a, b))
					if not pass_walls:
						if d >= margin and d < band:
							_grid.set_point_weight_scale(cell, minf(_grid.get_point_weight_scale(cell), GRID_TOWN_COST))
					elif d < RIVER_CLEARANCE:
						_grid.set_point_solid(cell, true)
					elif d < margin:
						_grid.set_point_weight_scale(cell, GRID_MARGIN_COST)
	for road in city.roads:
		_paint_band(_centres[road.x], _centres[road.y], GRID_ROAD_GAP, GRID_ROAD_COST)


func _lift_costs(p: Vector2, radius: float) -> Dictionary:
	var replaced := {}
	var spread := ceili(radius / GRID_CELL)
	var centre := _cell(p)
	for dx in range(-spread, spread + 1):
		for dy in range(-spread, spread + 1):
			var cell := centre + Vector2i(dx, dy)
			if _grid.is_in_boundsv(cell) and _cell_centre(cell).distance_to(p) < radius \
					and _grid.get_point_weight_scale(cell) > 1.0:
				replaced[cell] = _grid.get_point_weight_scale(cell)
				_grid.set_point_weight_scale(cell, 1.0)
	return replaced


func _paint_band(a: Vector2, b: Vector2, width: float, cost: float) -> void:
	var steps := maxi(1, ceili(a.distance_to(b) / (GRID_CELL * 0.5)))
	var spread := ceili(width / GRID_CELL)
	for s in steps + 1:
		var centre := _cell(a.lerp(b, float(s) / steps))
		for dx in range(-spread, spread + 1):
			for dy in range(-spread, spread + 1):
				var cell := centre + Vector2i(dx, dy)
				if _grid.is_in_boundsv(cell) and _grid.get_point_weight_scale(cell) < cost:
					_grid.set_point_weight_scale(cell, cost)


func _cell(p: Vector2) -> Vector2i:
	var cell := Vector2i(((p - _grid_origin) / GRID_CELL).floor())
	return cell.clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)


func _cell_centre(cell: Vector2i) -> Vector2:
	return _grid_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * GRID_CELL


func _keepout_distance(p: Vector2) -> float:
	var best := INF
	for k in _keepouts:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(k.x, k.y), Vector2(k.z, k.w))))
	return best


func _clear_of(p: Vector2) -> Vector2:
	for _try in 4:
		var push := Vector2.ZERO
		for k in _keepouts:
			var q := Geometry2D.get_closest_point_to_segment(p, Vector2(k.x, k.y), Vector2(k.z, k.w))
			var away := p - q
			var d := away.length()
			if d < RIVER_CLEARANCE:
				push += (away / d if d > 1e-6 else Vector2.UP) * (RIVER_CLEARANCE - d)
		if push == Vector2.ZERO:
			break
		p += push
	return p


func _settle_heights(city: CityGraph) -> void:
	var n := _centres.size()
	location_heights.resize(n)
	if _river_points.is_empty():
		for i in n:
			location_heights[i] = SLOPE * _road_distance[i]
		_add_valley(_centres[_outlet], _view(mouth), location_heights[_outlet], 0.0)
		for road in city.roads:
			_add_valley(_centres[road.x], _centres[road.y], location_heights[road.x], location_heights[road.y])
		return

	location_heights.fill(INF)
	var side_valley: Array[Vector3] = []
	side_valley.resize(n)
	for i in n:
		side_valley[i] = Vector3(0, 0, INF)
		for r in _river_points.size():
			for k in _river_points[r].size():
				var d := _map_distance(_centres[i], _river_points[r][k])
				var height := river_heights[r][k] + SLOPE * d
				if d <= SIDE_VALLEY_MAX and height < location_heights[i]:
					location_heights[i] = height
					side_valley[i] = Vector3(_river_points[r][k].x, _river_points[r][k].y, river_heights[r][k])
	for _pass in n:
		for road in city.roads:
			var length := _map_distance(_centres[road.x], _centres[road.y])
			for ends: Vector2i in [road, Vector2i(road.y, road.x)]:
				if location_heights[ends.y] + SLOPE * length < location_heights[ends.x]:
					location_heights[ends.x] = location_heights[ends.y] + SLOPE * length
					side_valley[ends.x] = Vector3(0, 0, INF)
	for i in n:
		if location_heights[i] == INF:
			var near := _nearest_river_point(_centres[i])
			var water := _river_points[int(near.x)][int(near.y)]
			location_heights[i] = river_heights[int(near.x)][int(near.y)] + SLOPE * _map_distance(_centres[i], water)
			side_valley[i] = Vector3(water.x, water.y, river_heights[int(near.x)][int(near.y)])

	for r in _river_points.size():
		var river := _river_points[r]
		var from := 0
		var piece := 0.0
		for k in range(1, river.size()):
			piece += river[k].distance_to(river[k - 1])
			if piece >= VALLEY_PIECE or k == river.size() - 1:
				_add_valley(river[from], river[k], river_heights[r][from], river_heights[r][k])
				from = k
				piece = 0.0
	for i in n:
		if side_valley[i].z < INF:
			_add_valley(_centres[i], Vector2(side_valley[i].x, side_valley[i].y), location_heights[i], side_valley[i].z)
	for road in city.roads:
		_add_road_valley(road.x, road.y)


func _add_road_valley(a: int, b: int) -> void:
	var from := _centres[a]
	var to := _centres[b]
	var crossings := []
	for r in _river_points.size():
		var river := _river_points[r]
		for k in river.size() - 1:
			var hit: Variant = Geometry2D.segment_intersects_segment(from, to, river[k], river[k + 1])
			if hit != null:
				crossings.append([from.distance_to(hit), hit, river_heights[r][k]])
	crossings.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var point := from
	var height := location_heights[a]
	for crossing: Array in crossings:
		_add_valley(point, crossing[1], height, crossing[2])
		point = crossing[1]
		height = crossing[2]
	_add_valley(point, to, height, location_heights[b])


func _add_valley(a: Vector2, b: Vector2, height_a: float, height_b: float) -> void:
	var from := _map(_location(a))
	var to := _map(_location(b))
	valleys.append(Vector4(from.x, from.y, to.x, to.y))
	valley_heights.append(Vector2(height_a, height_b))


func _edge_distance(pos: Vector2) -> float:
	return 0.5 - (pos - Vector2(0.5, 0.5)).dot(outward())


static func _map_distance(a: Vector2, b: Vector2) -> float:
	return Vector2((b.x - a.x) * Balance.MAP_ASPECT / VIEW_ASPECT, b.y - a.y).length()


static func _view(pos: Vector2) -> Vector2:
	return Vector2(pos.x * VIEW_ASPECT, pos.y)


static func _map(pos: Vector2) -> Vector2:
	return Vector2(pos.x * Balance.MAP_ASPECT, pos.y)


static func _location(p: Vector2) -> Vector2:
	return Vector2(p.x / VIEW_ASPECT, p.y)
