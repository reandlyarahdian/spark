extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "Night Crew"
	description = "Put up after dark: stealth cost ×%s." % Balance.NIGHT_CREW_STEALTH_MULT


func modify_post(plan: ActionPlan) -> void:
	plan.stealth_change *= Balance.NIGHT_CREW_STEALTH_MULT
