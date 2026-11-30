extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "Planned Route"
	description = "The route was planned ahead: your next WALK this turn costs no AP."


func modify_post(plan: ActionPlan) -> void:
	plan.grants.append(FreeWalk.new(title, description))


class FreeWalk extends Modifier:
	func _init(p_title: String, p_description: String) -> void:
		title = p_title
		description = p_description
		turns_left = 1

	func modify_action(plan: ActionPlan, _phase: PropagatePhase) -> void:
		if plan.action == "walk" and plan.ap_cost > 0:
			plan.ap_cost = 0
			plan.notes.append("%s: this walk is free" % title)
			plan.use_up(self)
