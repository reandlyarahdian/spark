class_name PropagatePhase
extends RefCounted

signal changed
signal acted(plan: ActionPlan)
signal message(text: String)
signal ended(outcome: Outcome)
signal condition_changed(condition_id: String)
signal local_event_started(event: LocalEvent)
signal patrol_added(patrol: Patrol)

enum Outcome {
	NONE,
	PHASE_COMPLETE,
	WON,
	CRUSHED,
	FOUND_OUT,
	ARRESTED,
	MARTYRED,
	FIZZLED,
}

var run: RunState
var turn := 1
var ap := Balance.AP_PER_TURN
var outcome := Outcome.NONE
var report := {"money": 0, "info": 0, "recruits": 0, "members_lost": 0, "posts": 0, "speeches": 0,
		"checks": 0, "mobilised": 0}
var last_tick: Array[Dictionary] = []
var last_check := {}
var last_member_rolls: Array[Dictionary] = []
var _tick_global: Dictionary[int, Vector2] = {}
var _arrested := false
var _free_walks_used := 0


func _init(p_run: RunState) -> void:
	run = p_run


func begin() -> void:
	_start_turn()
	plan_patrols()
	changed.emit()


func is_over() -> bool:
	return outcome != Outcome.NONE


func plan_walk(location_id: int) -> ActionPlan:
	return _modified(Balance.plan_walk(run.current_location(), run.city.locations[location_id], run.condition()))


func plan_talk() -> ActionPlan:
	return _modified(Balance.plan_talk(run.current_location(), run.condition()))


func plan_post(poster: Poster) -> ActionPlan:
	var plan := Balance.plan_post(poster, run.people, run.current_location(), run.condition())
	var up_here := run.posters_up_at(run.player_location)
	if up_here.size() >= Balance.POSTER_SLOTS:
		var oldest := up_here[0]
		plan.use_up(oldest)
		plan.notes.append("Replaces the oldest poster here: %s (%d turn%s left)." % [
				oldest.title, oldest.turns_left, "" if oldest.turns_left == 1 else "s"])
	for perk_id in poster.perks:
		Perks.get_perk(perk_id).modify_post(plan)
	plan.poster_up.describe(run.city)
	return _modified(plan)


func plan_work() -> ActionPlan:
	return _modified(Balance.plan_work(run.current_location(), run.condition()))


func plan_speech(tone: String) -> ActionPlan:
	return _modified(Balance.plan_speech(tone, run.city, run.current_location(), run.condition()))


func plan_mobilise() -> ActionPlan:
	return _modified(Balance.plan_mobilise(run.current_location()))


func can_do(plan: ActionPlan) -> bool:
	return not is_over() and ap >= plan.ap_cost


func can_walk_to(location_id: int) -> bool:
	return run.city.are_neighbors(run.player_location, location_id) and can_do(plan_walk(location_id))


func can_walk() -> bool:
	for neighbor_id in run.current_location().neighbors:
		if can_walk_to(neighbor_id):
			return true
	return false


func can_talk() -> bool:
	return can_do(plan_talk())


func can_work() -> bool:
	return can_do(plan_work())


func can_post(poster: Poster) -> bool:
	return poster in run.posters and can_do(plan_post(poster))


func can_post_any() -> bool:
	for poster in run.posters:
		if can_post(poster):
			return true
	return false


func event_allowing(action: String) -> LocalEvent:
	var event := LocalEvents.at(run, run.player_location)
	return event if event != null and action in event.actions else null


func can_speech(tone: String) -> bool:
	return event_allowing("speech") != null and can_do(plan_speech(tone))


func can_speech_any() -> bool:
	for tone: String in Balance.SPEECH_TONES:
		if can_speech(tone):
			return true
	return false


func mobilise_open(loc: Location) -> bool:
	return loc.influence_full() and not loc.mobilised and LocalEvents.at(run, loc.id) == null


func can_mobilise() -> bool:
	return mobilise_open(run.current_location()) and can_do(plan_mobilise())


func recruit_chance(loc: Location) -> float:
	return Balance.recruit_chance(loc, run.condition())


func wage_at(loc: Location) -> int:
	return Balance.wage(loc.wage, run.condition())


func plan_patrols() -> void:
	var city := run.city
	var was_chasing := chaser()
	if patrols_hold():
		for patrol in run.patrols:
			patrol.task = Patrol.Task.HOLD
			patrol.target_id = patrol.location_id
			patrol.next_id = patrol.location_id
		if not is_over():
			_say_chase(was_chasing)
		return
	var free: Array[Patrol] = []
	var taken := {}
	for patrol in run.patrols:
		if patrol.diverted_turns > 0 and patrol.location_id != patrol.diverted_to:
			patrol.task = Patrol.Task.DIVERTED
			patrol.target_id = patrol.diverted_to
			patrol.next_id = city.step_toward(patrol.location_id, patrol.diverted_to)
		else:
			patrol.diverted_turns = 0
			free.append(patrol)
	for modifier in run.modifiers:
		if modifier is LocalEvent and modifier.id == "insurrection" and not modifier.finished:
			_send_nearest(free, modifier.location_id, Patrol.Task.INSURRECTION, taken)
	if run.stealth < Balance.CHASE_STEALTH_BELOW:
		_send_nearest(free, run.player_location, Patrol.Task.CHASE, taken)
	var attention: Array[float] = []
	for loc in city.locations:
		attention.append(police_attention(loc))
	for patrol in free:
		var roads_away := city.road_distances(patrol.location_id)
		var best := -1
		var best_score := Balance.PATROL_HOTSPOT
		for loc in city.locations:
			var score := attention[loc.id] - Balance.ATTENTION_PER_ROAD * roads_away[loc.id]
			if score >= best_score and not taken.has(loc.id):
				best = loc.id
				best_score = score
		if best >= 0:
			taken[best] = true
			patrol.task = Patrol.Task.HOTSPOT
			patrol.target_id = best
		else:
			patrol.task = Patrol.Task.ROUTE
			if patrol.location_id == patrol.route[patrol.route_index]:
				patrol.route_index = (patrol.route_index + 1) % patrol.route.size()
			patrol.target_id = patrol.route[patrol.route_index]
		patrol.next_id = city.step_toward(patrol.location_id, patrol.target_id)
	if not is_over():
		_say_chase(was_chasing)


func police_attention(loc: Location) -> float:
	return Balance.police_attention(loc, run.poster_visibility_at(loc.id))


func patrols_hold() -> bool:
	return run.condition().get("patrols_hold", false)


func chaser() -> Patrol:
	for patrol in run.patrols:
		if patrol.task == Patrol.Task.CHASE:
			return patrol
	return null


func chaser_reaches(location_id: int) -> bool:
	var patrol := chaser()
	return patrol != null and (patrol.location_id == location_id
			or run.city.are_neighbors(patrol.location_id, location_id))


func _send_nearest(free: Array[Patrol], location_id: int, task: Patrol.Task, taken: Dictionary) -> void:
	var roads_away := run.city.road_distances(location_id)
	var nearest: Patrol = null
	for patrol in free:
		if nearest == null or roads_away[patrol.location_id] < roads_away[nearest.location_id]:
			nearest = patrol
	if nearest == null:
		return
	free.erase(nearest)
	taken[location_id] = true
	nearest.task = task
	nearest.target_id = location_id
	nearest.next_id = run.city.step_toward(nearest.location_id, location_id)


func divert_patrol(location_id: int, source: String) -> void:
	if patrols_hold():
		say("%s: the police hold their corners and ignore it." % source)
		return
	var city := run.city
	var roads_away := city.road_distances(location_id)
	var nearest: Patrol = null
	for patrol in run.patrols:
		if patrol.task == Patrol.Task.INSURRECTION or patrol.task == Patrol.Task.DIVERTED:
			continue
		if nearest == null or roads_away[patrol.location_id] < roads_away[nearest.location_id]:
			nearest = patrol
	if nearest == null:
		say("%s: no police patrol took the bait." % source)
		return
	var choices: Array[int] = []
	var farthest := nearest.location_id
	for loc in city.locations:
		if loc.id == nearest.location_id:
			continue
		if roads_away[loc.id] >= Balance.FALSE_LEAD_MIN_ROADS:
			choices.append(loc.id)
		if roads_away[loc.id] > roads_away[farthest]:
			farthest = loc.id
	var decoy := farthest if choices.is_empty() else choices[run.rng.randi_range(0, choices.size() - 1)]
	var who := "The police patrol after you" if nearest.task == Patrol.Task.CHASE else "The police patrol"
	nearest.diverted_to = decoy
	nearest.diverted_turns = Balance.FALSE_LEAD_TURNS
	nearest.task = Patrol.Task.DIVERTED
	nearest.target_id = decoy
	nearest.next_id = city.step_toward(nearest.location_id, decoy)
	say("[b]%s:[/b] %s at %s follows a false lead toward %s." % [
			source, who, city.locations[nearest.location_id].name, city.locations[decoy].name])


func _say_chase(was_chasing: Patrol) -> void:
	var patrol := chaser()
	if patrol != null and patrol != was_chasing:
		say("[b]Your stealth is below %d: the police patrol at %s is after you.[/b] On END TURN it moves one road toward wherever you are." % [
				roundi(Balance.CHASE_STEALTH_BELOW), run.city.locations[patrol.location_id].name])
	elif patrol == null and was_chasing != null:
		if patrols_hold():
			say("The police patrol after you holds its corner at %s for now." % [
					run.city.locations[was_chasing.location_id].name])
		elif run.stealth >= Balance.CHASE_STEALTH_BELOW:
			say("The police patrol after you has lost your trail.")
		else:
			say("The police patrol after you was called away to the insurrection.")


func patrol_within_reach(location_id: int) -> bool:
	if run.patrol_at(location_id) != null:
		return true
	if patrols_hold():
		return false
	for neighbor_id in run.city.locations[location_id].neighbors:
		if run.patrol_at(neighbor_id) != null:
			return true
	return false


func check_preview() -> Dictionary:
	var cond := run.condition()
	var lost := run.stealth_loss(Balance.patrol_check_stealth(cond))
	var after: float = run.stealth - run.stealth_loss(cond["stealth_drain"]) - lost
	return {"stealth": lost, "chance": Balance.arrest_chance(after)}


func walk(location_id: int) -> bool:
	if not can_walk_to(location_id):
		return false
	var plan := plan_walk(location_id)
	var free_by_condition := _condition_free_walk_open()
	_carry_out(plan)
	if free_by_condition:
		_free_walks_used += 1
	run.player_location = location_id
	var text := "Walked to %s%s." % [plan.target.name, " (free)" if plan.ap_cost == 0 else ""]
	if plan.stealth_change < 0.0:
		text += " [b]The police patrol there stopped you.[/b] Stealth %+.0f." % plan.stealth_change
	say(text)
	_after_action(plan)
	return true


func talk() -> bool:
	if not can_talk():
		return false
	var plan := plan_talk()
	_carry_out(plan)
	var text := "Talked with people at %s: +%d info" % [plan.location.name, plan.info]
	if plan.recruit_chance > 0.0:
		plan.roll = Dice.roll_at_least(run.rng, plan.recruit_chance)
	if plan.roll != null and plan.roll.hit:
		var loc := plan.location
		run.people += 1
		Balance.add_member(loc)
		report["recruits"] += 1
		text += ", and someone joined you (influence here %+d)" % roundi(Balance.member_influence(loc.population))
		if mobilise_open(loc):
			text += ". [b]Influence here is full: you can MOBILISE.[/b]"
	say("%s. Stealth %+.1f." % [text, plan.stealth_change])
	_after_action(plan)
	return true


func post(poster: Poster) -> bool:
	if not can_post(poster):
		return false
	var plan := plan_post(poster)
	run.posters.erase(poster)
	_carry_out(plan)
	report["posts"] += 1
	var article := "an" if poster.name.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a"
	var gains := ""
	if plan.money > 0:
		gains += " +%d Nuxt." % plan.money
	if plan.info > 0:
		gains += " +%d info." % plan.info
	say("Put up %s %s at %s; it stays up %d turns. Stealth %+.1f.%s" % [
			article, poster.name, plan.location.name, plan.poster_up.turns_left, plan.stealth_change, gains])
	_after_action(plan)
	return true


func work() -> bool:
	if not can_work():
		return false
	var plan := plan_work()
	_carry_out(plan)
	say("Worked a shift at %s: +%d Nuxt. Keeping a cover, stealth %+.0f." % [
			plan.location.name, plan.money, plan.stealth_change])
	_after_action(plan)
	return true


func speech(tone: String) -> bool:
	if not can_speech(tone):
		return false
	var plan := plan_speech(tone)
	_carry_out(plan)
	report["speeches"] += 1
	var text := "Gave a %s to the crowd at %s." % [
			Balance.SPEECH_TONES[tone]["name"].to_lower(), plan.location.name]
	if plan.risk_hit:
		text += " [b]You were spotted![/b] Stealth %+.0f." % plan.risk_stealth_change
	else:
		text += " You slipped away unseen."
	say(text)
	_after_action(plan)
	return true


func mobilise() -> bool:
	if not can_mobilise():
		return false
	var plan := plan_mobilise()
	_carry_out(plan)
	plan.location.mobilised = true
	report["mobilised"] += 1
	say("[b]Your members at %s mobilised.[/b] Crowds fill the streets: give a SPEECH here before they go home." % [
			plan.location.name])
	_after_action(plan)
	return true


func end_turn() -> void:
	if is_over():
		return
	var consciousness_before := run.consciousness
	var anger_before := run.anger
	_world_tick()
	say("Turn %d ends. The city moves: consciousness %+.1f, anger %+.1f." % [
		turn, run.consciousness - consciousness_before, run.anger - anger_before])
	_patrol_tick()
	_add_patrols()
	turn += 1
	ap = Balance.AP_PER_TURN
	_free_walks_used = 0
	_tick_condition()
	_check_outcome(true)
	if not is_over():
		_start_turn()
	_count_down_modifiers()
	if not is_over():
		_start_local_events()
	plan_patrols()
	changed.emit()


func say(text: String) -> void:
	message.emit(text)


func add_global_from(location_id: int, amount: Vector2) -> void:
	run.add_global(amount.x, amount.y)
	_tick_global[location_id] = _tick_global.get(location_id, Vector2.ZERO) + amount


func add_info(amount: int) -> void:
	run.info += amount
	report["info"] += amount


func _modified(plan: ActionPlan) -> ActionPlan:
	_apply_condition(plan)
	_apply_origin(plan)
	_apply_patrols(plan)
	for modifier in run.modifiers:
		if not modifier.finished:
			modifier.modify_action(plan, self)
	plan.risk_chance = Dice.snap(plan.risk_chance)
	plan.recruit_chance = Dice.snap(plan.recruit_chance)
	return plan


func _apply_condition(plan: ActionPlan) -> void:
	var cond := run.condition()
	var condition_name: String = cond["name"]
	match plan.action:
		"walk":
			if cond.get("walk_ap_mult", 1.0) != 1.0:
				plan.notes.append("%s: WALK costs ×%s AP." % [condition_name, _times(cond["walk_ap_mult"])])
			if _condition_free_walk_open() and plan.ap_cost > 0:
				plan.ap_cost = 0
				plan.notes.append("%s: your first walk each turn is free." % condition_name)
			var stop := Balance.patrol_walk_in_stealth(cond)
			if stop > 0.0 and run.patrol_at(plan.target.id) != null:
				plan.stealth_change -= stop
				plan.warnings.append("%s: the police patrol at %s stops you on the way in." % [
						condition_name, plan.target.name])
		"post":
			if cond.get("poster_mult", 1.0) != 1.0:
				plan.notes.append("%s: the poster's effect ×%s." % [condition_name, _times(cond["poster_mult"])])
		"work":
			if cond["wage_mult"] != 1.0:
				plan.notes.append("%s: wages ×%s." % [condition_name, _times(cond["wage_mult"])])
			if cond.get("work_stealth_mult", 1.0) != 1.0:
				plan.notes.append("%s: stealth back ×%s." % [condition_name, _times(cond["work_stealth_mult"])])


func _condition_free_walk_open() -> bool:
	return _free_walks_used < run.condition().get("free_walks", 0)


static func _times(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")


func _apply_origin(plan: ActionPlan) -> void:
	var mult := Balance.origin_stealth_cost(run.origin_id)
	if mult == 1.0 or (plan.stealth_change >= 0.0 and plan.risk_stealth_change >= 0.0):
		return
	if plan.stealth_change < 0.0:
		plan.stealth_change *= mult
	if plan.risk_stealth_change < 0.0:
		plan.risk_stealth_change *= mult
	plan.notes.append("Your background (%s): stealth cost ×%s." % [
			run.origin()["name"], str(snappedf(mult, 0.01)).trim_suffix(".0")])


func _apply_patrols(plan: ActionPlan) -> void:
	var mult := Balance.PATROL_STEALTH_MULT
	match plan.action:
		"talk", "post":
			if run.patrol_at(plan.location.id) != null and plan.stealth_change < 0.0 and plan.patrol_cover:
				plan.notes.append("A lookout keeps watch: the police patrol here doesn't raise the stealth cost.")
			elif run.patrol_at(plan.location.id) != null and plan.stealth_change < 0.0:
				plan.stealth_change *= mult
				plan.warnings.append("Police patrol here: stealth cost ×%s." % str(mult).trim_suffix(".0"))
		"speech":
			if run.patrol_at(plan.location.id) != null:
				plan.risk_chance = minf(plan.risk_chance * mult, Balance.SPEECH_RISK_MAX)
				plan.warnings.append("Police patrol here: chance to be spotted ×%s." % str(mult).trim_suffix(".0"))
		"walk":
			if run.patrol_at(plan.target.id) != null:
				plan.warnings.append("Police patrol at %s: TALK and POST there cost ×%s stealth." % [
						plan.target.name, str(mult).trim_suffix(".0")])
			if chaser_reaches(plan.target.id):
				plan.warnings.append("The patrol after you is within one road of %s: end the turn there and it reaches you." % [
						plan.target.name])


func _carry_out(plan: ActionPlan) -> void:
	ap -= plan.ap_cost
	var noise := maxf(-plan.stealth_change, 0.0) + plan.risk_chance * maxf(-plan.risk_stealth_change, 0.0)
	(plan.target if plan.action == "walk" else plan.location).noise += noise
	var locations := run.city.locations
	for id: int in plan.effects:
		locations[id].consciousness += plan.effects[id].x
		locations[id].anger += plan.effects[id].y
	for id: int in plan.surveillance:
		locations[id].surveillance += plan.surveillance[id]
	for loc in locations:
		loc.clamp_stats()
	run.add_global(plan.to_global.x, plan.to_global.y)
	run.change_stealth(plan.stealth_change)
	if plan.risk_chance > 0.0:
		plan.roll = Dice.roll_at_most(run.rng, plan.risk_chance)
		plan.risk_hit = plan.roll.hit
		if plan.risk_hit:
			run.change_stealth(plan.risk_stealth_change)
	run.money += plan.money
	report["money"] += plan.money
	run.info += plan.info
	report["info"] += plan.info
	for modifier in plan.used_up:
		modifier.finished = true
	run.modifiers.append_array(plan.grants)
	_remove_finished_modifiers()


func _after_action(plan: ActionPlan) -> void:
	acted.emit(plan)
	_check_outcome(false)
	changed.emit()


func _world_tick() -> void:
	var cond := run.condition()
	var city := run.city
	var before: Array[Vector2] = []
	for loc in city.locations:
		before.append(Vector2(loc.consciousness, loc.anger))

	_tick_global.clear()
	for modifier in run.modifiers.duplicate():
		if not modifier.finished:
			modifier.on_turn_end(self)
	city.spread(Balance.CONSCIOUSNESS_SPREAD, Balance.ANGER_SPREAD)
	for loc in city.locations:
		Balance.tick_location(loc, cond)
		_lose_members(loc, Balance.shift_influence(loc, run.organise_mult_at(loc.id)))

	last_tick.clear()
	var total := Vector2.ZERO
	var population := city.total_population()
	for loc in city.locations:
		var contribution := Balance.contribution(loc, population)
		total += contribution
		last_tick.append({
			"id": loc.id,
			"change": Vector2(loc.consciousness, loc.anger) - before[loc.id],
			"contribution": contribution + _tick_global.get(loc.id, Vector2.ZERO),
		})
	run.add_global(total.x, total.y)

	var drain := run.stealth_loss(cond["stealth_drain"])
	if drain > 0.0:
		run.change_stealth(-drain)
		say("%s: suspicion builds, stealth -%.0f." % [cond["name"], drain])
	var stolen := Balance.money_theft(run.money, cond)
	if stolen > 0:
		run.money -= stolen
		say("%s: %d Nuxt of yours went missing." % [cond["name"], stolen])


func _patrol_tick() -> void:
	last_check = {}
	last_member_rolls.clear()
	var city := run.city
	for patrol in run.patrols:
		if patrol.task == Patrol.Task.CHASE:
			patrol.target_id = run.player_location
			patrol.next_id = city.step_toward(patrol.location_id, run.player_location)
		patrol.came_from = patrol.location_id
		patrol.location_id = patrol.next_id
		if patrol.diverted_turns > 0:
			patrol.diverted_turns -= 1
		var loc := city.locations[patrol.location_id]
		loc.noise = 0.0
		loc.surveillance += Balance.PATROL_SURVEILLANCE
		loc.clamp_stats()
		if loc.members > 0 and Balance.member_arrest_chance() > 0.0:
			var roll := Dice.roll_at_most(run.rng, Balance.member_arrest_chance())
			last_member_rolls.append({"location": loc.id, "roll": roll})
			if roll.hit:
				_arrest_member(loc)
	for loc in city.locations:
		loc.noise *= Balance.NOISE_KEPT
	if run.patrol_at(run.player_location) != null:
		_patrol_check()


func _arrest_member(loc: Location) -> void:
	Balance.remove_member(loc)
	run.people -= 1
	report["members_lost"] += 1
	say("[b]A police patrol at %s arrested one of your members.[/b] People %d." % [loc.name, run.people])


func _patrol_check() -> void:
	var loc := run.current_location()
	var before := run.stealth
	run.change_stealth(-run.stealth_loss(Balance.patrol_check_stealth(run.condition())))
	var lost := before - run.stealth
	report["checks"] += 1
	var chance := Balance.arrest_chance(run.stealth)
	var roll: Dice.Roll = Dice.roll_at_most(run.rng, chance) if chance > 0.0 else null
	_arrested = roll != null and roll.hit
	last_check = {"location": loc.id, "stealth": lost, "chance": chance, "arrested": _arrested, "roll": roll}
	if _arrested:
		say("[b]A police patrol stopped you at %s and took you in.[/b]" % loc.name)
	elif chance > 0.0:
		say("[b]A police patrol checked your papers at %s.[/b] Stealth -%d. They let you go (dice %d, arrest on %s)." % [
				loc.name, roundi(lost), roll.total(), roll.rule()])
	else:
		say("[b]A police patrol checked your papers at %s.[/b] Stealth -%d." % [loc.name, roundi(lost)])


func _add_patrols() -> void:
	while run.patrols.size() < Balance.patrols_wanted(run.anger):
		var patrol := run.add_patrol()
		say("[b]More police on the streets.[/b] A new patrol sets out from %s." % [
				run.city.locations[patrol.location_id].name])
		patrol_added.emit(patrol)


func _lose_members(loc: Location, lost: int) -> void:
	if lost <= 0:
		return
	run.people -= lost
	report["members_lost"] += lost
	say("[b]The government won back ground at %s:[/b] %s arrested. People %d." % [
			loc.name, "a member was" if lost == 1 else "%d members were" % lost, run.people])


func _start_turn() -> void:
	for modifier in run.modifiers.duplicate():
		if not modifier.finished:
			modifier.on_turn_start(self)


func _count_down_modifiers() -> void:
	for modifier in run.modifiers:
		if modifier.turns_left > 0:
			modifier.turns_left -= 1
			if modifier.turns_left == 0:
				modifier.finished = true
	_remove_finished_modifiers()


func _remove_finished_modifiers() -> void:
	var removed := true
	while removed:
		removed = false
		for i in range(run.modifiers.size() - 1, -1, -1):
			var modifier := run.modifiers[i]
			if modifier.finished:
				run.modifiers.remove_at(i)
				modifier.on_finished(self)
				removed = true


func _start_local_events() -> void:
	for event in LocalEvents.roll(run):
		say("[b]%s.[/b] %s" % [event.headline(run.city), event.description])
		local_event_started.emit(event)


func _tick_condition() -> void:
	run.condition_turns_left -= 1
	if run.condition_turns_left > 0:
		return
	run.roll_condition()
	var cond := run.condition()
	say("[b]Event: %s.[/b] %s" % [cond["name"], cond["description"]])
	condition_changed.emit(run.condition_id)


func _check_outcome(turn_ended: bool) -> void:
	if is_over():
		return
	var caught := _arrested or run.stealth <= 0.0
	var risen := run.anger >= Balance.STAT_MAX and run.consciousness >= Balance.CONSCIOUSNESS_TO_WIN
	if caught and risen:
		_finish(Outcome.MARTYRED)
	elif _arrested:
		_finish(Outcome.ARRESTED)
	elif run.stealth <= 0.0:
		_finish(Outcome.FOUND_OUT)
	elif run.anger >= Balance.STAT_MAX:
		_finish(Outcome.WON if run.consciousness >= Balance.CONSCIOUSNESS_TO_WIN else Outcome.CRUSHED)
	elif turn_ended and turn > Balance.TURNS_PER_PHASE:
		_finish(Outcome.FIZZLED if run.round_number >= Balance.ROUNDS else Outcome.PHASE_COMPLETE)


func _finish(result: Outcome) -> void:
	outcome = result
	run.last_propagate_report = report.duplicate()
	ended.emit(result)
