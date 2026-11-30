extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "Aura Farming"
	description = "While it is up, your members here push influence ×%s as hard every turn." % \
			str(Balance.AURA_FARMING_ORGANISE_MULT).trim_suffix(".0")


func modify_post(plan: ActionPlan) -> void:
	plan.poster_up.organise_mult = Balance.AURA_FARMING_ORGANISE_MULT
