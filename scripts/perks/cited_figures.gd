extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Cited Figures"
	description = "Backed with real numbers: consciousness %+d before the format." % roundi(
			Balance.CITED_FIGURES_CONSCIOUSNESS)


func design_bonus() -> Vector3:
	return Vector3(Balance.CITED_FIGURES_CONSCIOUSNESS, 0.0, 0.0)
