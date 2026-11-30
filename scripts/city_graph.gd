class_name CityGraph
extends RefCounted

const LOCATION_NAMES := {
	"elite": ["Bukit Rendah", "Griya Yogya", "Villa Merah", "Sebelas Naga", "Tembok Oslo"],
	"industrial": ["Gudang Gula", "Gudang Merica", "Terminal Listrik", "Tenaga Air Hujan",
			"Kapal Karam", "Pabrik Kapur", ],
	"slum": ["Rawa Rawa", "Pasar Ikan", "Pasar Burung", "Pasar Hewan", "Kali Item", "Tanah Merah",
			"Rel Kereta"],
	"education": ["Universitas", "Kampus Timur", "Kampus Utara", "Perpustakaan Kota", "Sekolah Tinggi"],
}

var locations: Array[Location] = []
var roads: Array[Vector2i] = []
var terrain: Terrain:
	get:
		if _terrain == null:
			_terrain = Terrain.generate(self, _terrain_seed)
		return _terrain

var _terrain: Terrain
var _terrain_seed := 0


static func generate(rng: RandomNumberGenerator) -> CityGraph:
	var graph := CityGraph.new()
	graph._terrain_seed = hash(rng.state)
	var count := rng.randi_range(Balance.LOCATION_COUNT_MIN, Balance.LOCATION_COUNT_MAX)
	var points := _scatter_points(rng, count)

	for i in points.size():
		var loc := Location.new()
		loc.id = i
		loc.pos = Vector2(points[i].x / Balance.MAP_ASPECT, points[i].y)
		graph.locations.append(loc)

	graph._build_roads(points, rng)
	graph._assign_districts(rng)
	return graph


func are_neighbors(a: int, b: int) -> bool:
	return b in locations[a].neighbors


func total_population() -> int:
	var total := 0
	for loc in locations:
		total += loc.population
	return total


func average_consciousness() -> float:
	var total := 0.0
	for loc in locations:
		total += loc.consciousness * loc.population
	return total / total_population()


func average_anger() -> float:
	var total := 0.0
	for loc in locations:
		total += loc.anger * loc.population
	return total / total_population()


func road_distances(from: int) -> Array[int]:
	var roads_away: Array[int] = []
	roads_away.resize(locations.size())
	roads_away.fill(-1)
	roads_away[from] = 0
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var id: int = queue.pop_front()
		for neighbor_id in locations[id].neighbors:
			if roads_away[neighbor_id] < 0:
				roads_away[neighbor_id] = roads_away[id] + 1
				queue.append(neighbor_id)
	return roads_away


func step_toward(from: int, to: int) -> int:
	if from == to:
		return from
	var roads_away := road_distances(to)
	var best: int = locations[from].neighbors[0]
	for neighbor_id in locations[from].neighbors:
		if roads_away[neighbor_id] < roads_away[best]:
			best = neighbor_id
	return best


func patrol_route(start: int, rng: RandomNumberGenerator) -> Array[int]:
	var roads_away := road_distances(start)
	var near: Array[int] = []
	for loc in locations:
		if roads_away[loc.id] > 0 and roads_away[loc.id] <= Balance.PATROL_ROUTE_REACH:
			near.append(loc.id)
	var stops: Array[int] = [start]
	var wanted := rng.randi_range(Balance.PATROL_ROUTE_STOPS.x, Balance.PATROL_ROUTE_STOPS.y)
	while stops.size() < wanted and not near.is_empty():
		var total := 0.0
		for id in near:
			total += _route_weight(id)
		var roll := rng.randf() * total
		var picked: int = near[-1]
		for id in near:
			roll -= _route_weight(id)
			if roll < 0.0:
				picked = id
				break
		near.erase(picked)
		stops.append(picked)
	var middle := Vector2.ZERO
	for id in stops:
		middle += locations[id].pos
	middle /= stops.size()
	var start_angle := (locations[start].pos - middle).angle()
	var turn_from_start := func(id: int) -> float:
		return 0.0 if id == start else fposmod((locations[id].pos - middle).angle() - start_angle, TAU)
	stops.sort_custom(func(a: int, b: int) -> bool: return turn_from_start.call(a) < turn_from_start.call(b))
	return stops


func _route_weight(location_id: int) -> float:
	return Balance.PATROL_ROUTE_WEIGHT[Balance.district(locations[location_id])["police"]]


func least_watched_location(district_type := "") -> int:
	var best := -1
	for loc in locations:
		if district_type != "" and loc.district_type != district_type:
			continue
		if best < 0 or loc.surveillance < locations[best].surveillance:
			best = loc.id
	return maxi(best, 0)


func spread(consciousness_rate: float, anger_rate: float) -> void:
	var gain_c: Array[float] = []
	var gain_a: Array[float] = []
	gain_c.resize(locations.size())
	gain_a.resize(locations.size())
	gain_c.fill(0.0)
	gain_a.fill(0.0)

	for road in roads:
		var a := locations[road.x]
		var b := locations[road.y]
		var a_to_b := Balance.spread_weight(a.population, b.population)
		var b_to_a := Balance.spread_weight(b.population, a.population)
		gain_c[road.y] += Balance.spread_flow(a.consciousness, b.consciousness, consciousness_rate * a_to_b)
		gain_c[road.x] += Balance.spread_flow(b.consciousness, a.consciousness, consciousness_rate * b_to_a)
		gain_a[road.y] += Balance.spread_flow(a.anger, b.anger, anger_rate * a_to_b)
		gain_a[road.x] += Balance.spread_flow(b.anger, a.anger, anger_rate * b_to_a)

	for i in locations.size():
		locations[i].consciousness += gain_c[i]
		locations[i].anger += gain_a[i]
		locations[i].clamp_stats()


func _build_roads(points: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	var lengths := {}
	var triangles := Geometry2D.triangulate_delaunay(points)
	for t in range(0, triangles.size(), 3):
		for k in 3:
			var a := triangles[t + k]
			var b := triangles[t + (k + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			lengths[key] = points[a].distance_to(points[b])
	var candidates: Array = lengths.keys()
	candidates.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return lengths[x] < lengths[y])

	var parent: Array[int] = []
	for i in points.size():
		parent.append(i)
	for key: Vector2i in candidates:
		var root_a := _find(parent, key.x)
		var root_b := _find(parent, key.y)
		if root_a != root_b:
			parent[root_a] = root_b
			_add_road(key.x, key.y)
		elif lengths[key] <= Balance.EXTRA_ROAD_MAX_LENGTH and rng.randf() < Balance.EXTRA_ROAD_CHANCE:
			_add_road(key.x, key.y)

	for i in range(1, points.size()):
		if _find(parent, i) != _find(parent, 0):
			var nearest := 0
			for j in i:
				if points[i].distance_to(points[j]) < points[i].distance_to(points[nearest]):
					nearest = j
			parent[_find(parent, i)] = _find(parent, nearest)
			_add_road(nearest, i)


func _assign_districts(rng: RandomNumberGenerator) -> void:
	var mix: Dictionary = Balance.DISTRICT_MIX.get(locations.size(),
			Balance.DISTRICT_MIX[Balance.LOCATION_COUNT_MAX])
	var types: Array[String] = []
	for type_id: String in mix:
		for i in mix[type_id]:
			types.append(type_id)
	while types.size() < locations.size():
		types.append("industrial")
	types.resize(locations.size())
	_shuffle(types, rng)
	var names := {}
	for type_id: String in LOCATION_NAMES:
		names[type_id] = LOCATION_NAMES[type_id].duplicate()
		_shuffle(names[type_id], rng)
	for i in locations.size():
		var loc := locations[i]
		var type: Dictionary = Balance.DISTRICT_TYPES[types[i]]
		loc.district_type = types[i]
		loc.name = names[types[i]].pop_back() if not names[types[i]].is_empty() \
				else "%s %d" % [type["name"], i + 1]
		loc.population = _roll_step(rng, type["population"], Balance.POPULATION_STEP)
		loc.recruits_left = Balance.recruit_quota(loc.population)
		loc.consciousness = _rand_in(rng, type["start_consciousness"])
		loc.anger = _rand_in(rng, type["start_anger"])
		loc.base_surveillance = _rand_in(rng, type["surveillance"])
		loc.surveillance = loc.base_surveillance
		loc.wage = _roll_step(rng, type["wage"], Balance.WAGE_STEP)


static func _roll_step(rng: RandomNumberGenerator, range_: Vector2i, step: int) -> int:
	return rng.randi_range(range_.x / step, range_.y / step) * step


func _add_road(a: int, b: int) -> void:
	roads.append(Vector2i(a, b))
	locations[a].neighbors.append(b)
	locations[b].neighbors.append(a)


static func _find(parent: Array[int], i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _scatter_points(rng: RandomNumberGenerator, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var attempts := 0
	while points.size() < count and attempts < 10000:
		attempts += 1
		var p := Vector2(rng.randf() * Balance.MAP_ASPECT, rng.randf())
		var fits := true
		for q in points:
			if p.distance_to(q) < Balance.LOCATION_MIN_DISTANCE:
				fits = false
				break
		if fits:
			points.append(p)
	return points


static func _shuffle(array: Array, rng: RandomNumberGenerator) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = array[i]
		array[i] = array[j]
		array[j] = tmp


static func _rand_in(rng: RandomNumberGenerator, range_: Vector2) -> float:
	return rng.randf_range(range_.x, range_.y)
