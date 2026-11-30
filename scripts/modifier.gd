class_name Modifier
extends RefCounted

var title := ""
var description := ""
var location_id := -1
var turns_left := 1
var finished := false


func modify_action(_plan: ActionPlan, _phase: PropagatePhase) -> void:
	pass


func on_turn_end(_phase: PropagatePhase) -> void:
	pass


func on_turn_start(_phase: PropagatePhase) -> void:
	pass


func on_finished(_phase: PropagatePhase) -> void:
	pass


func status() -> String:
	if turns_left < 0:
		return title
	if turns_left == 1:
		return "%s, this turn" % title
	return "%s, %d turns" % [title, turns_left]
