class_name Balance
extends RefCounted

const ROUNDS := 4
const TURNS_PER_PHASE := 8
const AP_PER_TURN := 3

const AP_COST := {
	"walk": 1,
	"talk": 1,
	"post": 1,
	"work": 2,
	"speech": 2,
	"mobilise": 2,
}

const STAT_MAX := 100.0
const CONSCIOUSNESS_TO_WIN := 65.0

const START_PEOPLE := 1
const START_STEALTH := 100.0
const START_CONSCIOUSNESS := 0.0
const START_ANGER := 10.0

const ORIGINS := {
	"bourgeoisie": {
		"name": "Bourgeoisie",
		"description": "Property, connections, a good family name. Nobody looks twice at someone like you.",
		"district": "elite",
		"stealth": 1.5,
		"money": 30000,
		"posters": {"who_profits": 6, "wages_earned": 5, "study_circle": 3},
		"perks": 2,
	},
	"student": {
		"name": "University Student",
		"description": "A campus, a library and time to read. The police keep an eye on the campus.",
		"district": "education",
		"stealth": 1.0,
		"money": 10000,
		"posters": {"who_profits": 4, "wages_earned": 3, "study_circle": 2},
		"perks": 2,
	},
	"worker": {
		"name": "Industrial Worker",
		"description": "Long shifts on the factory floor. You know what the work is worth, and what it is paid.",
		"district": "industrial",
		"stealth": 1.0,
		"money": 3000,
		"posters": {"who_profits": 1, "wages_earned": 1, "study_circle": 1},
		"perks": 1,
	},
	"poor_child": {
		"name": "Poor Child",
		"description": "Grew up in the slums with nothing. The police already know your face.",
		"district": "slum",
		"stealth": 0.5,
		"money": 1000,
		"posters": {"who_profits": 1, "wages_earned": 1},
		"perks": 1,
	},
}
const DEFAULT_ORIGIN := "student"


static func origin_stealth_cost(origin_id: String) -> float:
	return 1.0 / float(ORIGINS[origin_id]["stealth"])


static func origin_poster_count(origin_id: String) -> int:
	var total := 0
	for count: int in ORIGINS[origin_id]["posters"].values():
		total += count
	return total

const STUB_PREPARE_POSTERS := {"who_profits": 3, "wages_earned": 2, "study_circle": 2}
const STUB_PERK_POSTERS := 2
const STEALTH_RECOVERY_BETWEEN_ROUNDS := 15.0

const LOCATION_COUNT_MIN := 8
const LOCATION_COUNT_MAX := 11
const MAP_ASPECT := 1.8
const LOCATION_MIN_DISTANCE := 0.3
const EXTRA_ROAD_CHANCE := 0.6
const EXTRA_ROAD_MAX_LENGTH := 0.75

const POPULATION_STEP := 500
const WAGE_STEP := 50

const DISTRICT_TYPES := {
	"elite": {
		"name": "Elite District",
		"population": Vector2i(2000, 6000),
		"surveillance": Vector2(50.0, 65.0),
		"wage": Vector2i(1250, 1500),
		"start_consciousness": Vector2(0.0, 4.0),
		"start_anger": Vector2(0.0, 10.0),
		"consciousness": 0.7,
		"anger": 0.7,
		"recruit": 0.6,
		"police": "attract",
	},
	"industrial": {
		"name": "Industrial District",
		"population": Vector2i(10000, 25000),
		"surveillance": Vector2(30.0, 45.0),
		"wage": Vector2i(850, 1150),
		"start_consciousness": Vector2(6.0, 12.0),
		"start_anger": Vector2(5.0, 20.0),
		"consciousness": 1.3,
		"anger": 1.0,
		"recruit": 1.0,
		"police": "normal",
	},
	"slum": {
		"name": "Slum",
		"population": Vector2i(8000, 20000),
		"surveillance": Vector2(10.0, 20.0),
		"wage": Vector2i(600, 800),
		"start_consciousness": Vector2(0.0, 4.0),
		"start_anger": Vector2(10.0, 25.0),
		"consciousness": 0.7,
		"anger": 1.3,
		"recruit": 0.6,
		"police": "avoid",
	},
	"education": {
		"name": "Education District",
		"population": Vector2i(6000, 12000),
		"surveillance": Vector2(20.0, 35.0),
		"wage": Vector2i(850, 1150),
		"start_consciousness": Vector2(6.0, 12.0),
		"start_anger": Vector2(5.0, 20.0),
		"consciousness": 1.3,
		"anger": 1.0,
		"recruit": 1.5,
		"police": "attract",
	},
}
const DISTRICT_MIX := {
	8: {"elite": 1, "education": 2, "industrial": 2, "slum": 3},
	9: {"elite": 1, "education": 2, "industrial": 3, "slum": 3},
	10: {"elite": 1, "education": 2, "industrial": 3, "slum": 4},
	11: {"elite": 2, "education": 2, "industrial": 3, "slum": 4},
}
const POLICE_ATTENTION_MULT := {"attract": 1.5, "normal": 1.0, "avoid": 0.5}
const PATROL_ROUTE_WEIGHT := {"attract": 3.0, "normal": 1.0, "avoid": 0.25}


static func district(loc: Location) -> Dictionary:
	return DISTRICT_TYPES[loc.district_type]


static func respond(effect: Vector2, loc: Location) -> Vector2:
	var type := district(loc)
	return Vector2(_respond(effect.x, type["consciousness"]), _respond(effect.y, type["anger"]))


static func _respond(value: float, coefficient: float) -> float:
	return value * coefficient if value >= 0.0 else value / coefficient

const REF_POP := 10000.0
const PEOPLE_PER_RECRUIT := 5000


static func reach(population: int) -> float:
	return sqrt(population / REF_POP)


static func diluted(effect: Vector2, loc: Location) -> Vector2:
	return respond(effect, loc) / reach(loc.population)


static func recruit_quota(population: int) -> int:
	return maxi(1, population / PEOPLE_PER_RECRUIT)


static func spread_weight(from_pop: int, to_pop: int) -> float:
	return 2.0 * from_pop / (from_pop + to_pop)

const INFLUENCE_ORGANISE := 6.0
const INFLUENCE_PULL := 0.1
const INFLUENCE_ACTION_BONUS := 0.5
const INFLUENCE_COVER := 0.5
const INFLUENCE_CONSCIOUSNESS := 0.04
const INFLUENCE_WATCH := 0.5


static func member_influence(population: int) -> float:
	return STAT_MAX / recruit_quota(population)


static func influence_boost(loc: Location) -> float:
	return 1.0 + loc.influence / STAT_MAX * INFLUENCE_ACTION_BONUS


static func influence_cover(loc: Location) -> float:
	return 1.0 - loc.influence / STAT_MAX * INFLUENCE_COVER


static func watched_base(loc: Location) -> float:
	return loc.base_surveillance * (1.0 - loc.influence / STAT_MAX * INFLUENCE_WATCH)


static func add_member(loc: Location) -> void:
	loc.members += 1
	loc.recruits_left -= 1
	loc.influence = minf(loc.influence + member_influence(loc.population), loc.influence_cap())


static func remove_member(loc: Location) -> void:
	loc.members -= 1
	loc.recruits_left += 1
	loc.influence = clampf(loc.influence - member_influence(loc.population), 0.0, loc.influence_cap())


static func influence_trend(loc: Location, organise_mult := 1.0) -> float:
	if loc.members <= 0:
		return 0.0
	var push := INFLUENCE_ORGANISE * loc.members / recruit_quota(loc.population) * organise_mult
	var pull := INFLUENCE_PULL * loc.surveillance
	return minf(loc.influence + push - pull, loc.influence_cap()) - loc.influence


static func shift_influence(loc: Location, organise_mult := 1.0) -> int:
	loc.influence += influence_trend(loc, organise_mult)
	var lost := 0
	while loc.members > 0 and loc.influence <= STAT_MAX * (loc.members - 1) / recruit_quota(loc.population):
		loc.members -= 1
		loc.recruits_left += 1
		lost += 1
	loc.influence = clampf(loc.influence, 0.0, loc.influence_cap())
	return lost


static func plan_mobilise(loc: Location) -> ActionPlan:
	var plan := ActionPlan.new("mobilise", loc)
	plan.ap_cost = AP_COST["mobilise"]
	plan.grants.append(LocalEvents.create("insurrection", loc.id))
	return plan

const POSTER_TURN_FACTOR := 0.55
const POSTER_SURVEILLANCE := 0.2
const POSTER_SLOTS := 3
const POST_NEIGHBOR_FACTOR := 0.4
const POST_GLOBAL_FACTOR := 0.15
const PEOPLE_POST_BONUS := 0.08


static func post_power(people: int) -> float:
	return 1.0 + PEOPLE_POST_BONUS * maxi(people - 1, 0)


static func plan_post(poster: Poster, people: int, loc: Location, condition: Dictionary) -> ActionPlan:
	var plan := ActionPlan.new("post", loc)
	plan.poster = poster
	plan.ap_cost = AP_COST["post"]
	var effect: Vector2 = Vector2(poster.consciousness, poster.anger) * post_power(people) * POSTER_TURN_FACTOR \
			* influence_boost(loc) * condition.get("poster_mult", 1.0)
	plan.poster_up = PosterUp.new(poster, loc.id, effect, poster.visibility * POSTER_SURVEILLANCE, poster.turns)
	plan.grants.append(plan.poster_up)
	plan.stealth_change = -stealth_cost(poster.visibility, loc, condition)
	_note_influence(plan, "effect", true)
	return plan


static func poster_turn_effects(effect: Vector2, neighbor_factor: float, city: CityGraph,
		loc: Location) -> Dictionary[int, Vector2]:
	var effects: Dictionary[int, Vector2] = {loc.id: diluted(effect, loc)}
	for neighbor_id in loc.neighbors:
		effects[neighbor_id] = diluted(effect * neighbor_factor, city.locations[neighbor_id])
	return effects


static func poster_turn_global(effect: Vector2, loc: Location) -> Vector2:
	return respond(effect, loc) * POST_GLOBAL_FACTOR * reach(loc.population)


const EXPOSURE_BASE := 0.3


static func stealth_cost(base_cost: float, loc: Location, condition: Dictionary) -> float:
	return base_cost * ((EXPOSURE_BASE + loc.surveillance / 100.0) * condition["stealth_mult"]) \
			* influence_cover(loc)


static func _note_influence(plan: ActionPlan, boosted: String, covered: bool) -> void:
	var loc := plan.location
	if loc.influence <= 0.0:
		return
	var parts := PackedStringArray()
	if boosted != "":
		parts.append("%s +%d%%" % [boosted, roundi((influence_boost(loc) - 1.0) * 100.0)])
	if covered:
		parts.append("stealth cost −%d%%" % roundi((1.0 - influence_cover(loc)) * 100.0))
	if not parts.is_empty():
		plan.notes.append("Your members here: %s." % ", ".join(parts))


const TALK_INFO := 1
const TALK_STEALTH_COST := 2.0
const RECRUIT_BASE_CHANCE := 0.2
const RECRUIT_STAT_SCALE := 400.0
const RECRUIT_MAX_CHANCE := 0.9


static func plan_talk(loc: Location, condition: Dictionary) -> ActionPlan:
	var plan := ActionPlan.new("talk", loc)
	plan.ap_cost = AP_COST["talk"]
	plan.info = TALK_INFO
	plan.recruit_chance = recruit_chance(loc, condition)
	plan.stealth_change = -stealth_cost(TALK_STEALTH_COST, loc, condition)
	_note_influence(plan, "recruit chance" if plan.recruit_chance > 0.0 else "", true)
	return plan


static func recruit_chance(loc: Location, condition: Dictionary) -> float:
	if loc.recruits_left <= 0:
		return 0.0
	var chance := RECRUIT_BASE_CHANCE + (loc.anger + loc.consciousness) / RECRUIT_STAT_SCALE
	return Dice.snap(clampf(chance * condition["recruit_mult"] * reach(loc.population) * influence_boost(loc)
			* district(loc)["recruit"], 0.0, RECRUIT_MAX_CHANCE))


const WORK_STEALTH_RECOVERY := 5.0


static func plan_work(loc: Location, condition: Dictionary) -> ActionPlan:
	var plan := ActionPlan.new("work", loc)
	plan.ap_cost = AP_COST["work"]
	plan.money = wage(loc.wage, condition)
	plan.stealth_change = WORK_STEALTH_RECOVERY * condition.get("work_stealth_mult", 1.0)
	return plan


static func plan_walk(from: Location, to: Location, condition: Dictionary) -> ActionPlan:
	var plan := ActionPlan.new("walk", from)
	plan.target = to
	plan.ap_cost = roundi(AP_COST["walk"] * condition.get("walk_ap_mult", 1.0))
	return plan


static func wage(base_wage: int, condition: Dictionary) -> int:
	return roundi(base_wage * condition["wage_mult"])

const CONSCIOUSNESS_SPREAD := 0.04
const ANGER_SPREAD := 0.12


static func spread_flow(from_value: float, to_value: float, rate: float) -> float:
	return maxf(from_value - to_value, 0.0) * rate


const PROPAGANDA_DECAY := 0.03
const HOTSPOT_ANGER := 50.0
const SURVEILLANCE_HOTSPOT := 0.04
const SURVEILLANCE_RELAX := 1.0


static func tick_location(loc: Location, condition: Dictionary) -> void:
	loc.anger += condition["anger_drift"]
	loc.consciousness += loc.influence * INFLUENCE_CONSCIOUSNESS
	loc.consciousness -= loc.surveillance * PROPAGANDA_DECAY
	var heat := maxf(loc.anger - HOTSPOT_ANGER, 0.0) * SURVEILLANCE_HOTSPOT
	loc.surveillance = move_toward(loc.surveillance, watched_base(loc), SURVEILLANCE_RELAX)
	loc.surveillance += heat + condition["surveillance_drift"]
	loc.clamp_stats()


const CONSCIOUSNESS_NEUTRAL := 30.0
const ANGER_NEUTRAL := 20.0
const CONSCIOUSNESS_CONTRIBUTION := 0.015
const ANGER_CONTRIBUTION := 0.1


static func contribution(loc: Location, total_population: int) -> Vector2:
	return Vector2(
			(loc.consciousness - CONSCIOUSNESS_NEUTRAL) * CONSCIOUSNESS_CONTRIBUTION,
			(loc.anger - ANGER_NEUTRAL) * ANGER_CONTRIBUTION) * loc.population / total_population

const SPEECH_TONES := {
	"calm": {
		"name": "Calm Speech",
		"description": "Explain who is to blame. Mostly consciousness, a smaller risk.",
		"consciousness": 30.0,
		"anger": 5.0,
		"risk": 0.10,
	},
	"fiery": {
		"name": "Fiery Speech",
		"description": "Whip the crowd up. Mostly anger, a bigger risk.",
		"consciousness": 5.0,
		"anger": 35.0,
		"risk": 0.25,
	},
}
const SPEECH_NEIGHBOR_FACTOR := 0.5
const SPEECH_GLOBAL_FACTOR := 0.15
const SPEECH_SURVEILLANCE_GAIN := 8.0
const SPEECH_RISK_PER_SURVEILLANCE := 0.4
const SPEECH_RISK_MAX := 0.9
const SPEECH_SPOTTED_STEALTH := 30.0


static func speech_risk(base_risk: float, surveillance: float, condition: Dictionary) -> float:
	var chance: float = (base_risk + surveillance / 100.0 * SPEECH_RISK_PER_SURVEILLANCE) * condition["stealth_mult"]
	return Dice.snap(clampf(chance, 0.0, SPEECH_RISK_MAX))


static func plan_speech(tone_id: String, city: CityGraph, loc: Location, condition: Dictionary) -> ActionPlan:
	var tone: Dictionary = SPEECH_TONES[tone_id]
	var plan := ActionPlan.new("speech", loc)
	plan.tone = tone_id
	plan.ap_cost = AP_COST["speech"]
	var effect := Vector2(tone["consciousness"], tone["anger"]) * influence_boost(loc)
	plan.add_effect(loc.id, diluted(effect, loc))
	for neighbor_id in loc.neighbors:
		plan.add_effect(neighbor_id, diluted(effect * SPEECH_NEIGHBOR_FACTOR, city.locations[neighbor_id]))
	plan.surveillance[loc.id] = SPEECH_SURVEILLANCE_GAIN
	plan.to_global = respond(effect, loc) * SPEECH_GLOBAL_FACTOR * reach(loc.population)
	plan.risk_chance = speech_risk(tone["risk"], loc.surveillance, condition)
	plan.risk_stealth_change = -SPEECH_SPOTTED_STEALTH
	_note_influence(plan, "effect", false)
	return plan

const LOCAL_EVENTS_MAX := 2
const LOCAL_EVENTS_PER_TURN := 1

const INSURRECTION_TURNS := 3
const INSURRECTION_BASE_CHANCE := 0.005
const INSURRECTION_ANGER_FROM := 35.0
const INSURRECTION_CHANCE_PER_ANGER := 0.004
const INSURRECTION_ANGER := 2.0
const INSURRECTION_SURVEILLANCE := 4.0


static func insurrection_chance(loc: Location) -> float:
	return INSURRECTION_BASE_CHANCE + maxf(loc.anger - INSURRECTION_ANGER_FROM, 0.0) * INSURRECTION_CHANCE_PER_ANGER

const PATROL_ANGER_STEPS := [40.0, 75.0]
const PATROL_ROUTE_STOPS := Vector2i(3, 5)
const PATROL_ROUTE_REACH := 2
const PATROL_HOTSPOT := 70.0
const CHASE_STEALTH_BELOW := 30.0
const PATROL_STEALTH_MULT := 2.0
const PATROL_SURVEILLANCE := 5.0
const PATROL_MEMBER_ARREST_CHANCE := 0.35
const PATROL_CHECK_STEALTH := 10.0
const ARREST_STEALTH_FROM := 50.0
const ARREST_CHANCE_MAX := 0.5
const ATTENTION_POSTER_VISIBILITY := 2.0
const ATTENTION_NOISE := 4.0
const ATTENTION_PER_ROAD := 5.0
const NOISE_KEPT := 0.5


static func patrols_wanted(global_anger: float) -> int:
	var count := 1
	for step: float in PATROL_ANGER_STEPS:
		if global_anger >= step:
			count += 1
	return count


static func police_attention(loc: Location, poster_visibility: float) -> float:
	return (loc.anger + poster_visibility * ATTENTION_POSTER_VISIBILITY + loc.noise * ATTENTION_NOISE) \
			* POLICE_ATTENTION_MULT[district(loc)["police"]]


static func patrol_check_stealth(condition: Dictionary) -> float:
	return condition.get("check_stealth", PATROL_CHECK_STEALTH) * condition["stealth_mult"]


static func patrol_walk_in_stealth(condition: Dictionary) -> float:
	return condition.get("walk_in_stealth", 0.0) * condition["stealth_mult"]


static func arrest_chance(stealth: float) -> float:
	return Dice.snap(clampf((ARREST_STEALTH_FROM - stealth) / ARREST_STEALTH_FROM, 0.0, 1.0) * ARREST_CHANCE_MAX)


static func member_arrest_chance() -> float:
	return Dice.snap(PATROL_MEMBER_ARREST_CHANCE)

const PERK_DRAFT_SIZE := 3
const GACHA_COST := 3
const PERK_TIER_WEIGHTS := {"design": 70.0, "tactic": 25.0, "lasting": 5.0}

const CITED_FIGURES_CONSCIOUSNESS := 4.0
const NAMED_CULPRITS_ANGER := 4.0
const UNSIGNED_VISIBILITY := -3.0
const WORKERS_TESTIMONY_BONUS := Vector3(2.0, 2.0, 0.0)
const BLUNT_LANGUAGE_BONUS := Vector3(0.0, 7.0, 3.0)
const SMALL_PRINT_BONUS := Vector3(-2.0, 0.0, -5.0)

const NIGHT_CREW_STEALTH_MULT := 0.5
const WRITE_TO_US_INFO := 3
const DONATION_PER_RESIDENT := 0.03
const DONATION_STEP := 10
const FALSE_LEAD_MIN_ROADS := 2
const FALSE_LEAD_TURNS := 2
const ECHO_FACTOR := 0.25
const MEETING_PLACE_AP := 1
const AURA_FARMING_ORGANISE_MULT := 2.0
const STRIKE_CALL_CHANCE := 0.15
const READING_LIST_CONSCIOUSNESS := 40.0
const READING_LIST_EVERY := 2
const READING_LIST_INFO := 1


static func donation(population: int) -> int:
	return snappedi(roundi(population * DONATION_PER_RESIDENT), DONATION_STEP)

const MESSAGES := {
	"who_profits": {
		"art": "res://sprites/posters/Poster - Who profits from the crisis.png",
		"headline": "Who profits from the crisis?",
		"kind": "Explanatory question",
		"consciousness": 12.0, "anger": 2.0, "visibility": 6.0,
		"unlock": [],
	},
	"wages_earned": {
		"art": "res://sprites/posters/Poster - We did the work pay the wages.png",
		"headline": "We did the work. Pay the wages.",
		"kind": "Agitation",
		"consciousness": 3.0, "anger": 9.0, "visibility": 8.0,
		"unlock": [],
	},
	"survival_cost": {
		"art": "res://sprites/posters/Poster_Our wages bought less this week.png",
		"headline": "Our wages bought less this week.",
		"kind": "Agitation",
		"consciousness": 4.0, "anger": 8.0, "visibility": 7.0,
		"unlock": ["public_claim"],
	},
	"price_explained": {
		"art": "res://sprites/posters/Poster - Where does the price go.png",
		"headline": "Where does the price go?",
		"kind": "Propaganda",
		"consciousness": 14.0, "anger": 1.0, "visibility": 7.0,
		"unlock": ["investigated_prices"],
	},
	"collective_voice": {
		"art": "res://sprites/posters/Poster - A payment today a voice tomorrow.png",
		"headline": "A payment today, a voice tomorrow.",
		"kind": "Agitation and propaganda",
		"consciousness": 10.0, "anger": 6.0, "visibility": 8.0,
		"unlock": ["demand_continued"],
	},
	"study_circle": {
		"art": "res://sprites/posters/Poster - Read the ledger together.png",
		"headline": "Read the ledger together.",
		"kind": "Reflective propaganda",
		"consciousness": 8.0, "anger": -4.0, "visibility": 6.0,
		"unlock": ["study_circle", "discussion_route"],
	},
}

const SLIDER_RANGE := 6.0
const EXPLANATION_VISIBILITY := 0.5
const EMOTION_VISIBILITY := 0.5

const FORMATS := {
	"leaflet": {"name": "Leaflet", "mult": 0.7, "paper": 150, "turns": 2},
	"poster": {"name": "Poster", "mult": 1.0, "paper": 300, "turns": 3},
	"banner": {"name": "Banner", "mult": 1.6, "paper": 700, "turns": 4},
}
const GLUES := {
	"starch": {"name": "Starch paste", "cost": 50, "turns": 0},
	"strong": {"name": "Strong glue", "cost": 200, "turns": 2},
}
const MEANS := [
	{"name": "Handwritten", "deviation": 5.0, "copies": 4, "price": 0},
	{"name": "Stencil", "deviation": 3.0, "copies": 6, "price": 3000},
	{"name": "Screen print", "deviation": 2.0, "copies": 8, "price": 6000},
	{"name": "Photocopier", "deviation": 1.0, "copies": 12, "price": 10000},
]


static func design_target(message_id: String, adjust_consciousness: float, adjust_anger: float,
		format_id: String, perk_bonus := Vector3.ZERO) -> Vector3:
	var message: Dictionary = MESSAGES[message_id]
	var base_c: float = message["consciousness"]
	var base_a: float = message["anger"]
	var c := maxf(base_c + adjust_consciousness, 0.0)
	var a := base_a + adjust_anger
	var extra_explanation := maxf(c - base_c, 0.0)
	var extra_emotion := maxf(absf(a) - absf(base_a), 0.0)
	var v: float = message["visibility"] \
			+ EXPLANATION_VISIBILITY * extra_explanation + EMOTION_VISIBILITY * extra_emotion
	var stats := Vector3(c, a, v) + perk_bonus
	stats.x = maxf(stats.x, 0.0)
	stats.z = maxf(stats.z, 0.0)
	return stats * float(FORMATS[format_id]["mult"])


static func roll_print(target: Vector3, means_level: int, rng: RandomNumberGenerator) -> Vector3:
	var deviation: float = MEANS[means_level]["deviation"]
	return Vector3(
			maxf(roundf(target.x + rng.randf_range(-deviation, deviation)), 0.0),
			roundf(target.y + rng.randf_range(-deviation, deviation)),
			roundf(target.z))


static func print_cost(format_id: String, glue_id: String, copies: int, condition: Dictionary) -> int:
	var per_copy: int = FORMATS[format_id]["paper"] + GLUES[glue_id]["cost"]
	return roundi(per_copy * copies * condition["price_mult"])


static func poster_turns(format_id: String, glue_id: String) -> int:
	return FORMATS[format_id]["turns"] + GLUES[glue_id]["turns"]


static func means_price(level: int, condition: Dictionary) -> int:
	return roundi(MEANS[level]["price"] * condition["price_mult"])


const PREPARE_EVENTS := {
	"price_of_survival": {
		"title": "The price of survival",
		"situation": "Food costs have risen while wages remain unchanged. People notice the "
				+ "immediate hardship, but disagree about its cause.",
		"choices": [
			{
				"name": "Investigate the accounts",
				"info": 2,
				"consciousness": 6.0,
				"flags": ["investigated_prices"],
				"now": "Local consciousness +6.",
				"later": "Unlocks the message “Where does the price go?”.",
			},
			{
				"name": "Fund a relief table",
				"money": 4000,
				"members": 1,
				"anger": -6.0,
				"flags": ["relief_network"],
				"members_next": 1,
				"now": "Local anger −6.",
				"later": "+1 member when the next Prepare phase opens, from people met at the table.",
			},
			{
				"name": "Publish a public demand",
				"anger": 6.0,
				"surveillance": 3.0,
				"flags": ["public_claim"],
				"now": "Local anger +6, surveillance +3.",
				"later": "Unlocks the message “Our wages bought less this week.”",
			},
		],
	},
}

const CONDITIONS := {
	"normal": {
		"name": "Normal",
		"description": "Business as usual.",
		"weight": 3.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 1.0,
		"price_mult": 1.0,
	},
	"corruption": {
		"name": "Corruption Scandal",
		"description": "A minister's new yacht made the news. Anger rises, prices soar, recruiting is easier.",
		"weight": 1.0,
		"anger_drift": 1.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.6,
		"wage_mult": 1.0,
		"price_mult": 1.8,
	},
	"crackdown": {
		"name": "Crackdown",
		"description": "Police on every corner. Every action is riskier and suspicion builds each turn.",
		"weight": 1.0,
		"anger_drift": 0.8,
		"stealth_mult": 1.5,
		"stealth_drain": 3.0,
		"surveillance_drift": 1.5,
		"recruit_mult": 0.7,
		"wage_mult": 1.0,
		"price_mult": 1.0,
	},
	"layoffs": {
		"name": "Mass Layoffs",
		"description": "Factories cut shifts. Work pays less, people are angrier and easier to reach.",
		"weight": 1.0,
		"anger_drift": 1.0,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.3,
		"wage_mult": 0.6,
		"price_mult": 1.2,
	},
	"brutality": {
		"name": "Police Brutality",
		"description": "Footage of police beating a protester is everywhere. Posters hit harder, but patrols hold their corners and come down hard on anyone who crosses them.",
		"weight": 1.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 1.0,
		"price_mult": 1.0,
		"poster_mult": 1.5,
		"patrols_hold": true,
		"check_stealth": 20.0,
		"walk_in_stealth": 20.0,
	},
	"crime": {
		"name": "High Crime Rate",
		"description": "Break-ins every night, and nobody is ever caught. Money kept around goes missing.",
		"weight": 1.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 1.0,
		"price_mult": 1.0,
		"money_theft": 0.1,
	},
	"solidarity": {
		"name": "Solidarity Among People",
		"description": "Anger has turned into mutual aid. Neighbours give you rides and pass you from door to door.",
		"weight": 1.0,
		"min_anger": 50.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 1.0,
		"price_mult": 1.0,
		"free_walks": 1,
	},
	"charity": {
		"name": "People's Charity",
		"description": "Collections and shared kitchens in every street. Work pays double, and the people around you cover for you.",
		"weight": 1.0,
		"min_anger": 50.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 2.0,
		"price_mult": 1.0,
		"work_stealth_mult": 2.0,
	},
	"gas_price": {
		"name": "Unstable Gas Price",
		"description": "Fuel costs something new every morning. Getting across the city takes twice as long.",
		"weight": 1.0,
		"anger_drift": 0.5,
		"stealth_mult": 1.0,
		"stealth_drain": 0.0,
		"surveillance_drift": 0.0,
		"recruit_mult": 1.0,
		"wage_mult": 1.0,
		"price_mult": 1.0,
		"walk_ap_mult": 2.0,
	},
}
const CONDITION_MIN_TURNS := 2
const CONDITION_MAX_TURNS := 4


static func condition_open(condition: Dictionary, global_anger: float) -> bool:
	return global_anger >= condition.get("min_anger", 0.0)


static func money_theft(money: int, condition: Dictionary) -> int:
	return roundi(maxi(money, 0) * condition.get("money_theft", 0.0))
