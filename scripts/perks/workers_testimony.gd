extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Workers' Testimony"
	description = "Quotes the workers themselves: %s before the format." % bonus_text(Balance.WORKERS_TESTIMONY_BONUS)


func design_bonus() -> Vector3:
	return Balance.WORKERS_TESTIMONY_BONUS
