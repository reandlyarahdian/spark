class_name LocalEvents
extends RefCounted

const ALL := {
	"insurrection": preload("res://scripts/local_events/insurrection.gd"),
}


static func create(id: String, location_id: int) -> LocalEvent:
	var event: LocalEvent = ALL[id].new(location_id)
	event.id = id
	return event


static func at(run: RunState, location_id: int) -> LocalEvent:
	for modifier in run.modifiers:
		if modifier is LocalEvent and modifier.location_id == location_id and not modifier.finished:
			return modifier
	return null


static func active_count(run: RunState) -> int:
	var count := 0
	for modifier in run.modifiers:
		if modifier is LocalEvent and not modifier.finished:
			count += 1
	return count


static func roll(run: RunState) -> Array[LocalEvent]:
	var started: Array[LocalEvent] = []
	var room := mini(Balance.LOCAL_EVENTS_MAX - active_count(run), Balance.LOCAL_EVENTS_PER_TURN)
	var order := range(run.city.locations.size())
	for i in range(order.size() - 1, 0, -1):
		var j := run.rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	for location_id: int in order:
		if started.size() >= room:
			break
		if at(run, location_id) != null:
			continue
		var loc := run.city.locations[location_id]
		for id: String in ALL:
			if run.rng.randf() < ALL[id].chance(loc, run):
				started.append(create(id, location_id))
				break
	run.modifiers.append_array(started)
	return started
