extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "Word of Mouth"
	description = "People pass it on. While it is up, connected locations get %d%% of its effect every turn instead of %d%%." % [
			roundi((Balance.POST_NEIGHBOR_FACTOR + Balance.ECHO_FACTOR) * 100.0),
			roundi(Balance.POST_NEIGHBOR_FACTOR * 100.0)]


func modify_post(plan: ActionPlan) -> void:
	plan.poster_up.neighbor_factor += Balance.ECHO_FACTOR
