extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "Donation"
	description = "Asks for support: Nuxt when you put it up, more where more people live (%d per 10,000 residents)." % Balance.donation(10000)


func modify_post(plan: ActionPlan) -> void:
	var amount := Balance.donation(plan.location.population)
	plan.money += amount
	plan.notes.append("%s: +%d Nuxt from %s's people." % [title, amount, plan.location.name])
