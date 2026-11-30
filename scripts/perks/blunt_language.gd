extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Blunt Language"
	description = "Says it plainly: %s before the format." % bonus_text(Balance.BLUNT_LANGUAGE_BONUS)


func design_bonus() -> Vector3:
	return Balance.BLUNT_LANGUAGE_BONUS
