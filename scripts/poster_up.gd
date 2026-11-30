class_name PosterUp
extends Modifier

var poster: Poster
var effect := Vector2.ZERO
var neighbor_factor := Balance.POST_NEIGHBOR_FACTOR
var surveillance := 0.0
var linked: Array[Modifier] = []
var disguised := false
var organise_mult := 1.0
var insurrection_chance := 0.0


func _init(p_poster: Poster, at: int, p_effect: Vector2, p_surveillance: float, turns: int) -> void:
	poster = p_poster
	title = p_poster.name
	location_id = at
	effect = p_effect
	surveillance = p_surveillance
	turns_left = maxi(turns, 1)


func turn_effects(city: CityGraph) -> Dictionary[int, Vector2]:
	return Balance.poster_turn_effects(effect, neighbor_factor, city, city.locations[location_id])


func describe(city: CityGraph) -> void:
	var here: Vector2 = turn_effects(city)[location_id]
	description = "Every turn: consciousness %+.1f, anger %+.1f here, %d%% of its effect next door, surveillance %+.1f." % [
			here.x, here.y, roundi(neighbor_factor * 100.0), surveillance]


func on_turn_end(phase: PropagatePhase) -> void:
	var city := phase.run.city
	var effects := turn_effects(city)
	for id: int in effects:
		var loc := city.locations[id]
		loc.consciousness += effects[id].x
		loc.anger += effects[id].y
		loc.clamp_stats()
	var here := city.locations[location_id]
	here.surveillance += surveillance
	here.clamp_stats()
	phase.add_global_from(location_id, Balance.poster_turn_global(effect, here))


func on_finished(phase: PropagatePhase) -> void:
	for modifier in linked:
		modifier.finished = true
	phase.say("Your %s at %s came down." % [poster.name, phase.run.city.locations[location_id].name])
