extends PosterPerk


func _init() -> void:
	tier = "lasting"
	title = "YTTA"
	description = "Dressed up as an advert. While it is up, it adds no surveillance here and draws no police patrols."


func modify_post(plan: ActionPlan) -> void:
	plan.poster_up.surveillance = 0.0
	plan.poster_up.disguised = true
