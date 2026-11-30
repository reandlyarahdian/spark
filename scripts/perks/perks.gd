class_name Perks
extends RefCounted

const ALL := {
	"cited_figures": preload("res://scripts/perks/cited_figures.gd"),
	"named_culprits": preload("res://scripts/perks/named_culprits.gd"),
	"unsigned": preload("res://scripts/perks/unsigned.gd"),
	"workers_testimony": preload("res://scripts/perks/workers_testimony.gd"),
	"blunt_language": preload("res://scripts/perks/blunt_language.gd"),
	"small_print": preload("res://scripts/perks/small_print.gd"),
	"night_crew": preload("res://scripts/perks/night_crew.gd"),
	"planned_route": preload("res://scripts/perks/planned_route.gd"),
	"lookout": preload("res://scripts/perks/lookout.gd"),
	"false_lead": preload("res://scripts/perks/false_lead.gd"),
	"write_to_us": preload("res://scripts/perks/write_to_us.gd"),
	"donation": preload("res://scripts/perks/donation.gd"),
	"word_of_mouth": preload("res://scripts/perks/word_of_mouth.gd"),
	"meeting_place": preload("res://scripts/perks/meeting_place.gd"),
	"ytta": preload("res://scripts/perks/ytta.gd"),
	"aura_farming": preload("res://scripts/perks/aura_farming.gd"),
	"strike_call": preload("res://scripts/perks/strike_call.gd"),
	"reading_list": preload("res://scripts/perks/reading_list.gd"),
}

static var _instances := {}


static func get_perk(id: String) -> PosterPerk:
	if not _instances.has(id):
		var perk: PosterPerk = ALL[id].new()
		perk.id = id
		_instances[id] = perk
	return _instances[id]


static func in_tier(tier: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in ALL:
		if get_perk(id).tier == tier:
			ids.append(id)
	return ids


static func pull(rng: RandomNumberGenerator) -> String:
	var tiers: Array[String] = []
	var total := 0.0
	for tier: String in Balance.PERK_TIER_WEIGHTS:
		if not in_tier(tier).is_empty():
			tiers.append(tier)
			total += Balance.PERK_TIER_WEIGHTS[tier]
	var pick := rng.randf() * total
	var chosen := tiers[-1]
	for tier in tiers:
		pick -= Balance.PERK_TIER_WEIGHTS[tier]
		if pick <= 0.0:
			chosen = tier
			break
	var ids := in_tier(chosen)
	return ids[rng.randi_range(0, ids.size() - 1)]


static func draft(rng: RandomNumberGenerator, count := Balance.PERK_DRAFT_SIZE) -> Array[String]:
	var ids: Array[String] = []
	for id: String in ALL:
		if get_perk(id).tier != "design":
			ids.append(id)
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := ids[i]
		ids[i] = ids[j]
		ids[j] = swap
	return ids.slice(0, mini(count, ids.size()))
