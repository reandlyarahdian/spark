extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "False Lead"
	description = "Leaves a false trail: on END TURN the nearest police patrol heads off toward a location at least %d roads away, for %d turns." % [
			Balance.FALSE_LEAD_MIN_ROADS, Balance.FALSE_LEAD_TURNS]


func modify_post(plan: ActionPlan) -> void:
	plan.grants.append(Lead.new(title, description, plan.location.id))


class Lead extends Modifier:
	func _init(p_title: String, p_description: String, at: int) -> void:
		title = p_title
		description = p_description
		location_id = at
		turns_left = 1

	func on_turn_end(phase: PropagatePhase) -> void:
		phase.divert_patrol(location_id, title)
