extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Unsigned"
	description = "No name or symbol on it: visibility %+d before the format." % roundi(Balance.UNSIGNED_VISIBILITY)


func design_bonus() -> Vector3:
	return Vector3(0.0, 0.0, Balance.UNSIGNED_VISIBILITY)
