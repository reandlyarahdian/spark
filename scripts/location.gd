class_name Location
extends RefCounted

var id := 0
var name := ""
var pos := Vector2.ZERO
var neighbors: Array[int] = []
var district_type := "industrial"

var consciousness := 0.0
var anger := 0.0
var surveillance := 0.0
var base_surveillance := 0.0
var wage := 0
var population := 0
var recruits_left := 0
var members := 0
var influence := 0.0
var mobilised := false
var noise := 0.0


func influence_cap() -> float:
	return Balance.STAT_MAX * members / Balance.recruit_quota(population)


func influence_full() -> bool:
	return influence >= Balance.STAT_MAX


func clamp_stats() -> void:
	consciousness = clampf(consciousness, 0.0, Balance.STAT_MAX)
	anger = clampf(anger, 0.0, Balance.STAT_MAX)
	surveillance = clampf(surveillance, 0.0, Balance.STAT_MAX)
