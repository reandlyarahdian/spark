extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "Reading List"
	description = "Lists what to read. While it is up, every %d turns with consciousness here at %d or more: +%d info." % [
			Balance.READING_LIST_EVERY, roundi(Balance.READING_LIST_CONSCIOUSNESS), Balance.READING_LIST_INFO]


func modify_post(plan: ActionPlan) -> void:
	var readers := Readers.new(title, description, plan.location.id, plan.poster_up.turns_left)
	plan.poster_up.linked.append(readers)
	plan.grants.append(readers)


class Readers extends Modifier:
	var _turns_read := 0

	func _init(p_title: String, p_description: String, at: int, turns: int) -> void:
		title = p_title
		description = p_description
		location_id = at
		turns_left = turns

	func on_turn_end(phase: PropagatePhase) -> void:
		var loc := phase.run.city.locations[location_id]
		if loc.consciousness < Balance.READING_LIST_CONSCIOUSNESS:
			return
		_turns_read += 1
		if _turns_read % Balance.READING_LIST_EVERY == 0:
			phase.add_info(Balance.READING_LIST_INFO)
			phase.say("%s at %s: readers got in touch, +%d info." % [
					title, loc.name, Balance.READING_LIST_INFO])
