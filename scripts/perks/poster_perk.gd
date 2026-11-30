class_name PosterPerk
extends RefCounted

var id := ""
var title := ""
var description := ""
var tier := "tactic"


func design_bonus() -> Vector3:
	return Vector3.ZERO


func modify_post(_plan: ActionPlan) -> void:
	pass


static func bonus_text(bonus: Vector3) -> String:
	var parts := PackedStringArray()
	for i in 3:
		if bonus[i] != 0.0:
			parts.append("%s %s%d" % [["consciousness", "anger", "visibility"][i],
					"+" if bonus[i] > 0.0 else "−", absi(roundi(bonus[i]))])
	return ", ".join(parts)
