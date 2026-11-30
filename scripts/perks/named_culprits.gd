extends PosterPerk


func _init() -> void:
	tier = "design"
	title = "Named Culprits"
	description = "Says who is responsible: anger %+d before the format." % roundi(Balance.NAMED_CULPRITS_ANGER)


func design_bonus() -> Vector3:
	return Vector3(0.0, Balance.NAMED_CULPRITS_ANGER, 0.0)
