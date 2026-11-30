extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Small Print"
	description = "Set small and plain: %s before the format." % bonus_text(Balance.SMALL_PRINT_BONUS)


func design_bonus() -> Vector3:
	return Balance.SMALL_PRINT_BONUS
