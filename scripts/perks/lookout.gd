extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "Lookout"
	description = "Someone keeps watch while it goes up: a police patrol here doesn't raise its stealth cost."


func modify_post(plan: ActionPlan) -> void:
	plan.patrol_cover = true
