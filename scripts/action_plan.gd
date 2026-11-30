class_name ActionPlan
extends RefCounted

var action := ""
var location: Location
var target: Location
var poster: Poster
var poster_up: PosterUp
var tone := ""
var patrol_cover := false

var ap_cost := 0
var stealth_change := 0.0
var effects: Dictionary[int, Vector2] = {}
var surveillance: Dictionary[int, float] = {}
var to_global := Vector2.ZERO
var money := 0
var info := 0
var recruit_chance := 0.0

var risk_chance := 0.0
var risk_stealth_change := 0.0
var risk_hit := false
var roll: Dice.Roll = null

var grants: Array[Modifier] = []
var used_up: Array[Modifier] = []
var notes := PackedStringArray()
var warnings := PackedStringArray()


func _init(p_action: String, p_location: Location) -> void:
	action = p_action
	location = p_location


func add_effect(location_id: int, amount: Vector2) -> void:
	effects[location_id] = effects.get(location_id, Vector2.ZERO) + amount


func use_up(modifier: Modifier) -> void:
	used_up.append(modifier)
