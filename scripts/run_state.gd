class_name RunState
extends RefCounted

var rng := RandomNumberGenerator.new()
var origin_id := Balance.DEFAULT_ORIGIN
var tutorial := false
var city: CityGraph
var player_location := 0

var consciousness := 0.0
var anger := 0.0
var stealth := 0.0

var money := 0
var people := 0
var info := 0
var posters: Array[Poster] = []
var modifiers: Array[Modifier] = []
var patrols: Array[Patrol] = []

var round_number := 1
var condition_id := "normal"
var condition_turns_left := 0

var last_propagate_report := {}

var means_level := 0
var perk_stash: Array[String] = []
var ledger: Array[Dictionary] = []
var flags := {}
var members_next_prepare := 0


static func create(seed_value := -1, origin := Balance.DEFAULT_ORIGIN) -> RunState:
	var run := RunState.new()
	if seed_value >= 0:
		run.rng.seed = seed_value
	else:
		run.rng.randomize()
	run.origin_id = origin
	var background := run.origin()
	run.city = CityGraph.generate(run.rng)
	run.player_location = run.city.least_watched_location(background["district"])
	while run.patrols.size() < Balance.patrols_wanted(Balance.START_ANGER):
		run.add_patrol()
	run.consciousness = Balance.START_CONSCIOUSNESS
	run.anger = Balance.START_ANGER
	run.stealth = Balance.START_STEALTH
	run.money = background["money"]
	run.people = Balance.START_PEOPLE
	run.condition_turns_left = run.rng.randi_range(Balance.CONDITION_MIN_TURNS, Balance.CONDITION_MAX_TURNS)
	run.posters = make_posters(background["posters"])
	run.add_stub_perks(run.posters, background["perks"])
	return run


static func make_posters(counts: Dictionary) -> Array[Poster]:
	var made: Array[Poster] = []
	for message_id: String in counts:
		var design := PosterDesign.new()
		design.set_message(message_id)
		for i in counts[message_id]:
			made.append(design.make_poster(design.target()))
	return made


func condition() -> Dictionary:
	return Balance.CONDITIONS[condition_id]


func origin() -> Dictionary:
	return Balance.ORIGINS[origin_id]


func stealth_loss(amount: float) -> float:
	return amount * Balance.origin_stealth_cost(origin_id)


func current_location() -> Location:
	return city.locations[player_location]


func poster_total() -> int:
	return posters.size()


func means() -> Dictionary:
	return Balance.MEANS[means_level]


func message_unlocked(message_id: String) -> bool:
	var unlock: Array = Balance.MESSAGES[message_id]["unlock"]
	if unlock.is_empty():
		return true
	for flag: String in unlock:
		if flags.has(flag):
			return true
	return false


func event_resolved(event_id: String) -> bool:
	for entry in ledger:
		if entry["event"] == event_id:
			return true
	return false


func posters_up_at(location_id: int) -> Array[PosterUp]:
	var found: Array[PosterUp] = []
	for modifier in modifiers:
		if modifier is PosterUp and modifier.location_id == location_id and not modifier.finished:
			found.append(modifier)
	return found


func modifiers_at(location_id: int) -> Array[Modifier]:
	var found: Array[Modifier] = []
	for modifier in modifiers:
		if modifier.location_id == location_id:
			found.append(modifier)
	return found


func patrol_at(location_id: int) -> Patrol:
	for patrol in patrols:
		if patrol.location_id == location_id:
			return patrol
	return null


func add_patrol() -> Patrol:
	var best: Location = null
	for loc in city.locations:
		if loc.id == player_location or patrol_at(loc.id) != null:
			continue
		if best == null or loc.base_surveillance > best.base_surveillance:
			best = loc
	var patrol := Patrol.new(best.id if best != null else 0)
	patrol.route = city.patrol_route(patrol.location_id, rng)
	patrols.append(patrol)
	return patrol


func poster_visibility_at(location_id: int) -> float:
	var total := 0.0
	for poster_up in posters_up_at(location_id):
		if not poster_up.disguised:
			total += poster_up.poster.visibility
	return total


func organise_mult_at(location_id: int) -> float:
	var mult := 1.0
	for poster_up in posters_up_at(location_id):
		mult = maxf(mult, poster_up.organise_mult)
	return mult


func insurrection_bonus_at(location_id: int) -> float:
	var bonus := 0.0
	for poster_up in posters_up_at(location_id):
		bonus = maxf(bonus, poster_up.insurrection_chance)
	return bonus


func add_global(consciousness_delta: float, anger_delta: float) -> void:
	consciousness = clampf(consciousness + consciousness_delta, 0.0, Balance.STAT_MAX)
	anger = clampf(anger + anger_delta, 0.0, Balance.STAT_MAX)


func change_stealth(delta: float) -> void:
	stealth = clampf(stealth + delta, 0.0, Balance.STAT_MAX)


func roll_condition() -> void:
	var options: Array[String] = []
	var total := 0.0
	for id: String in Balance.CONDITIONS:
		if id != condition_id and Balance.condition_open(Balance.CONDITIONS[id], anger):
			options.append(id)
			total += Balance.CONDITIONS[id]["weight"]
	var pick := rng.randf() * total
	var chosen := options[-1]
	for id in options:
		pick -= Balance.CONDITIONS[id]["weight"]
		if pick <= 0.0:
			chosen = id
			break
	condition_id = chosen
	condition_turns_left = rng.randi_range(Balance.CONDITION_MIN_TURNS, Balance.CONDITION_MAX_TURNS)


func start_next_round() -> void:
	round_number += 1
	change_stealth(Balance.STEALTH_RECOVERY_BETWEEN_ROUNDS)


func apply_stub_prepare() -> void:
	var batch := make_posters(Balance.STUB_PREPARE_POSTERS)
	add_stub_perks(batch)
	posters.append_array(batch)


func add_stub_perks(batch: Array[Poster], count := Balance.STUB_PERK_POSTERS) -> void:
	var plain := batch.duplicate()
	for i in mini(count, plain.size()):
		var poster: Poster = plain.pop_at(rng.randi_range(0, plain.size() - 1))
		poster.perks.append(Perks.draft(rng)[0])
