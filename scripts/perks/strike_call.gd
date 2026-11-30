extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "Strike Call"
	description = "Calls for a strike. While it is up, the chance an insurrection starts here is +%d%% every turn." % \
			roundi(Balance.STRIKE_CALL_CHANCE * 100.0)


func modify_post(plan: ActionPlan) -> void:
	plan.poster_up.insurrection_chance = Balance.STRIKE_CALL_CHANCE
