extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "Meeting Place"
	description = "Gives a time and place to meet. While it is up, start a turn here: +%d AP." % Balance.MEETING_PLACE_AP


func modify_post(plan: ActionPlan) -> void:
	var meeting := Meeting.new(title, description, plan.location.id, plan.poster_up.turns_left)
	plan.poster_up.linked.append(meeting)
	plan.grants.append(meeting)


class Meeting extends Modifier:
	func _init(p_title: String, p_description: String, at: int, turns: int) -> void:
		title = p_title
		description = p_description
		location_id = at
		turns_left = turns

	func on_turn_start(phase: PropagatePhase) -> void:
		if phase.run.player_location != location_id:
			return
		phase.ap += Balance.MEETING_PLACE_AP
		phase.say("%s at %s: +%d AP this turn." % [
				title, phase.run.city.locations[location_id].name, Balance.MEETING_PLACE_AP])
