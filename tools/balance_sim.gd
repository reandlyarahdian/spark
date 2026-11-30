extends SceneTree

const GAMES := 400
const BOTS := ["smart", "speaker", "big_city", "naive", "random", "agitate_only"]

var origin := Balance.DEFAULT_ORIGIN


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if Balance.ORIGINS.has(arg):
			origin = arg
	print("origin: ", origin)
	for bot in BOTS:
		var counts := {}
		var round_sum := 0.0
		var consciousness_sum := 0.0
		var tally := {"events": 0, "speeches": 0, "phases": 0, "members_lost": 0, "checks": 0, "patrols": 0,
				"mobilised": 0}
		for i in GAMES:
			var result := _play(i, bot, tally)
			var outcome: String = PropagatePhase.Outcome.keys()[result[0]]
			counts[outcome] = counts.get(outcome, 0) + 1
			round_sum += result[1]
			consciousness_sum += result[2]
		print("%-13s %s  avg end round %.2f  avg consciousness %.1f  insurrections/round %.2f  speeches/round %.2f  members arrested/run %.2f  police checks/run %.2f  patrols at end %.2f  mobilised/run %.2f" % [
			bot, counts, round_sum / GAMES, consciousness_sum / GAMES,
			float(tally["events"]) / tally["phases"], float(tally["speeches"]) / tally["phases"],
			float(tally["members_lost"]) / GAMES, float(tally["checks"]) / GAMES,
			float(tally["patrols"]) / GAMES, float(tally["mobilised"]) / GAMES])
		_print_tasks(tally)
		_print_tiers(tally)
	quit()


func _print_tasks(tally: Dictionary) -> void:
	var total := 0
	for task: String in Patrol.Task.keys():
		total += tally.get("task_" + task, 0)
	total = maxi(total, 1)
	var parts := PackedStringArray()
	for task: String in Patrol.Task.keys():
		parts.append("%s %d%%" % [task.to_lower(), roundi(100.0 * tally.get("task_" + task, 0) / total)])
	print("    patrol turns: " + "  ".join(parts))


func _print_tiers(tally: Dictionary) -> void:
	var speeches := maxi(_sum(tally, "speech_"), 1)
	var posts := maxi(_sum(tally, "post_"), 1)
	for tier in TIERS:
		var city_rounds := maxi(tally.get("city_rounds_" + tier, 0), 1)
		var quota := maxi(tally.get("quota_" + tier, 0), 1)
		print("    %-10s insurrections/city/round %.3f  speeches %3d%%  posts %3d%%  held %4.1f%% of quota (%d)  end-of-round consc %4.1f anger %4.1f influence %4.1f" % [
			tier,
			float(tally.get("ins_" + tier, 0)) / city_rounds,
			roundi(100.0 * tally.get("speech_" + tier, 0) / speeches),
			roundi(100.0 * tally.get("post_" + tier, 0) / posts),
			100.0 * tally.get("recruit_" + tier, 0) / quota, tally.get("recruit_" + tier, 0),
			tally.get("consc_" + tier, 0.0) / city_rounds,
			tally.get("anger_" + tier, 0.0) / city_rounds,
			tally.get("influence_" + tier, 0.0) / city_rounds])


const TIERS := ["elite", "industrial", "slum", "education"]


static func _tier(loc: Location) -> String:
	return loc.district_type


static func _add(tally: Dictionary, key: String, amount: Variant) -> void:
	tally[key] = tally.get(key, 0) + amount


static func _sum(tally: Dictionary, prefix: String) -> int:
	var total := 0
	for tier in TIERS:
		total += tally.get(prefix + tier, 0)
	return total


func _play(seed_value: int, bot: String, tally: Dictionary) -> Array:
	var run := RunState.create(seed_value, origin)
	var city := run.city
	while true:
		var phase := PropagatePhase.new(run)
		phase.local_event_started.connect(func(event: LocalEvent) -> void:
			tally["events"] += 1
			_add(tally, "ins_" + _tier(city.locations[event.location_id]), 1))
		phase.acted.connect(func(plan: ActionPlan) -> void:
			if plan.action in ["post", "speech"]:
				_add(tally, plan.action + "_" + _tier(plan.location), 1))
		phase.begin()
		var counted_turn := -1
		while not phase.is_over():
			if phase.turn != counted_turn:
				counted_turn = phase.turn
				for patrol in run.patrols:
					_add(tally, "task_" + Patrol.Task.keys()[patrol.task], 1)
			call("_" + bot, phase)
		tally["speeches"] += phase.report["speeches"]
		tally["members_lost"] += phase.report["members_lost"]
		tally["mobilised"] += phase.report["mobilised"]
		tally["checks"] += phase.report["checks"]
		tally["phases"] += 1
		for loc in city.locations:
			var tier := _tier(loc)
			_add(tally, "city_rounds_" + tier, 1)
			_add(tally, "consc_" + tier, loc.consciousness)
			_add(tally, "anger_" + tier, loc.anger)
			_add(tally, "influence_" + tier, loc.influence)
		if phase.outcome != PropagatePhase.Outcome.PHASE_COMPLETE:
			for loc in city.locations:
				var tier := _tier(loc)
				var quota := Balance.recruit_quota(loc.population)
				_add(tally, "quota_" + tier, quota)
				_add(tally, "recruit_" + tier, quota - loc.recruits_left)
			tally["patrols"] += run.patrols.size()
			return [phase.outcome, run.round_number, run.consciousness]
		run.apply_stub_prepare()
		run.start_next_round()
	return []


func _best_poster(run: RunState, score: Callable) -> Poster:
	var best: Poster = null
	for poster in run.posters:
		if best == null or score.call(poster) > score.call(best):
			best = poster
	return best


func _dodge(phase: PropagatePhase) -> bool:
	var run := phase.run
	if phase.is_over() or not phase.patrol_within_reach(run.player_location):
		return false
	var best := -1
	for n in run.current_location().neighbors:
		if phase.patrol_within_reach(n) or not phase.can_walk_to(n):
			continue
		if best < 0 or run.city.locations[n].surveillance < run.city.locations[best].surveillance:
			best = n
	if best < 0:
		return false
	return phase.walk(best)


func _smart(phase: PropagatePhase) -> void:
	var run := phase.run
	for _i in 10:
		if phase.ap <= 0 or phase.is_over():
			break
		if phase.ap <= Balance.AP_COST["walk"] + 1 and _dodge(phase):
			continue
		var loc := run.current_location()
		var safe_stealth := Balance.ARREST_STEALTH_FROM + Balance.PATROL_CHECK_STEALTH \
				if phase.patrol_within_reach(run.player_location) else 30.0
		if run.stealth < safe_stealth and phase.can_work():
			phase.work()
			continue
		if run.stealth > 50:
			var tone := "calm" if run.consciousness < Balance.CONSCIOUSNESS_TO_WIN else "fiery"
			if phase.can_speech(tone):
				phase.speech(tone)
				continue
			if phase.can_mobilise() and not phase.patrol_within_reach(run.player_location):
				phase.mobilise()
				continue
			if phase.ap >= Balance.AP_COST["speech"]:
				var crowd := -1
				for n in loc.neighbors:
					if LocalEvents.at(run, n) != null and not phase.patrol_within_reach(n) \
							and phase.ap >= phase.plan_walk(n).ap_cost + Balance.AP_COST["speech"]:
						crowd = n
				if crowd >= 0:
					phase.walk(crowd)
					continue
		if loc.surveillance > 50:
			var calmest := loc
			for n in loc.neighbors:
				if run.city.locations[n].surveillance < calmest.surveillance and not phase.patrol_within_reach(n):
					calmest = run.city.locations[n]
			if calmest != loc:
				phase.walk(calmest.id)
				continue
		var want: Poster = null
		if run.consciousness < Balance.CONSCIOUSNESS_TO_WIN:
			var calming := _best_poster(run, func(p: Poster) -> float: return -p.anger)
			var teaching := _best_poster(run, func(p: Poster) -> float: return p.consciousness)
			if run.anger > 70 and calming and calming.anger < 0:
				want = calming
			elif teaching and teaching.consciousness > teaching.anger:
				want = teaching
		else:
			var agitating := _best_poster(run, func(p: Poster) -> float: return p.anger)
			if agitating and agitating.anger > 0:
				want = agitating
		if want and phase.can_post(want) and -phase.plan_post(want).stealth_change < run.stealth - maxf(10.0, safe_stealth - 20.0):
			phase.post(want)
			continue
		if phase.can_talk():
			phase.talk()
			continue
		break
	_dodge(phase)
	phase.end_turn()


func _speaker(phase: PropagatePhase) -> void:
	var run := phase.run
	for _i in 10:
		if phase.ap <= 0 or phase.is_over() or run.stealth <= 40:
			break
		var tone := "calm" if run.consciousness < Balance.CONSCIOUSNESS_TO_WIN else "fiery"
		if phase.can_speech(tone):
			phase.speech(tone)
			continue
		var step := _step_toward_event(run)
		if step >= 0 and phase.can_walk_to(step):
			phase.walk(step)
			continue
		break
	if not phase.is_over():
		_smart(phase)


func _step_toward_event(run: RunState) -> int:
	var start := run.player_location
	var first_step := {start: -1}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var id: int = queue.pop_front()
		if id != start and LocalEvents.at(run, id) != null:
			return first_step[id]
		for n in run.city.locations[id].neighbors:
			if not first_step.has(n):
				first_step[n] = n if id == start else first_step[id]
				queue.append(n)
	return -1


func _big_city(phase: PropagatePhase) -> void:
	var run := phase.run
	if phase.ap == Balance.AP_PER_TURN and run.stealth > 30:
		var here := run.current_location()
		var best := here
		for n in here.neighbors:
			var loc := run.city.locations[n]
			if loc.surveillance <= 50 and loc.population > best.population and not phase.patrol_within_reach(n):
				best = loc
		if best != here and best.population >= here.population * 1.5:
			phase.walk(best.id)
	if not phase.is_over():
		_smart(phase)


func _naive(phase: PropagatePhase) -> void:
	var run := phase.run
	for _i in 10:
		if phase.ap <= 0 or phase.is_over():
			break
		if run.stealth < 20 and phase.can_work():
			phase.work()
			continue
		if run.rng.randf() < 0.25:
			var roads := run.current_location().neighbors
			phase.walk(roads[run.rng.randi_range(0, roads.size() - 1)])
			continue
		var options: Array[Poster] = []
		for poster in run.posters:
			if poster.anger >= 0.0 and phase.can_post(poster):
				options.append(poster)
		if not options.is_empty():
			phase.post(options[run.rng.randi_range(0, options.size() - 1)])
			continue
		if phase.can_talk():
			phase.talk()
			continue
		break
	phase.end_turn()


func _random(phase: PropagatePhase) -> void:
	var run := phase.run
	for _i in 10:
		if phase.ap <= 0 or phase.is_over():
			break
		match run.rng.randi_range(0, 4):
			0:
				phase.talk()
			1:
				var roads := run.current_location().neighbors
				phase.walk(roads[run.rng.randi_range(0, roads.size() - 1)])
			2:
				if not run.posters.is_empty():
					phase.post(run.posters[run.rng.randi_range(0, run.posters.size() - 1)])
			3:
				phase.work()
			4:
				break
	phase.end_turn()


func _agitate_only(phase: PropagatePhase) -> void:
	var run := phase.run
	for _i in 10:
		if phase.ap <= 0 or phase.is_over():
			break
		var agitprop := _best_poster(run, func(p: Poster) -> float: return p.anger - p.consciousness)
		if run.stealth < 25 and phase.can_work():
			phase.work()
		elif agitprop and agitprop.anger > agitprop.consciousness and phase.can_post(agitprop):
			phase.post(agitprop)
		elif phase.can_talk():
			phase.talk()
		else:
			break
	phase.end_turn()
