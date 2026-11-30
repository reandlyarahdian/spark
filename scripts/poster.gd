class_name Poster
extends RefCounted

var name := ""
var message_id := ""
var description := ""
var consciousness := 0.0
var anger := 0.0
var visibility := 0.0
var perks: Array[String] = []
var format_id := ""
var turns := 0


func key() -> String:
	var sorted_perks := perks.duplicate()
	sorted_perks.sort()
	return var_to_str([name, format_id, consciousness, anger, visibility, turns, sorted_perks])
