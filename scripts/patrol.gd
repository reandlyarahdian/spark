class_name Patrol
extends RefCounted

enum Task {
	ROUTE,
	HOTSPOT,
	INSURRECTION,
	CHASE,
	HOLD,
	DIVERTED,
}

var location_id := 0
var came_from := 0
var target_id := 0
var next_id := 0
var task := Task.ROUTE
var route: Array[int] = []
var route_index := 0
var diverted_to := 0
var diverted_turns := 0


func _init(at: int) -> void:
	location_id = at
	came_from = at
	target_id = at
	next_id = at
	route = [at]
