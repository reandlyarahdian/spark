class_name PosterDesign
extends RefCounted

var message_id := ""
var adjust_consciousness := 0.0
var adjust_anger := 0.0
var format_id := "poster"
var glue_id := "starch"
var perk_id := ""


func message() -> Dictionary:
	return Balance.MESSAGES[message_id]


func set_message(id: String) -> void:
	message_id = id
	adjust_consciousness = 0.0
	adjust_anger = 0.0


func perk_bonus() -> Vector3:
	return Vector3.ZERO if perk_id.is_empty() else Perks.get_perk(perk_id).design_bonus()


func target() -> Vector3:
	return Balance.design_target(message_id, adjust_consciousness, adjust_anger, format_id, perk_bonus())


func turns() -> int:
	return Balance.poster_turns(format_id, glue_id)


func make_poster(stats: Vector3) -> Poster:
	var poster := Poster.new()
	poster.name = message()["headline"]
	poster.message_id = message_id
	poster.format_id = format_id
	poster.turns = turns()
	poster.description = "%s, %s, %s." % [Balance.FORMATS[format_id]["name"],
			message()["kind"].to_lower(), Balance.GLUES[glue_id]["name"].to_lower()]
	poster.consciousness = stats.x
	poster.anger = stats.y
	poster.visibility = stats.z
	if not perk_id.is_empty():
		poster.perks.append(perk_id)
	return poster
