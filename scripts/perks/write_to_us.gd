extends PosterPerk


func _init() -> void:
	tier = "tactic"
	title = "Write to Us"
	description = "Gives an address for letters: +%d info when you put it up." % Balance.WRITE_TO_US_INFO


func modify_post(plan: ActionPlan) -> void:
	plan.info += Balance.WRITE_TO_US_INFO
	plan.notes.append("%s: +%d info." % [title, Balance.WRITE_TO_US_INFO])
