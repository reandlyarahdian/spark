class_name PropagateTutorial
extends Tutorial

const DISTRICT_SENTENCE := {
	"elite": "The well-off live here. They are slow to anger and slow to learn, and the police are never far.",
	"industrial": "Factory workers live here, many of them. Ideas take hold well.",
	"slum": "The poor live here. Anger comes easily, ideas slowly, and the police keep away.",
	"education": "Students and teachers. Ideas take hold well and people join readily, but the police keep an eye on it.",
}

var view: PropagateScreen
var phase: PropagatePhase
var run: RunState
var _acted := {}
var _influence_explained := false


func _init(p_screen: PropagateScreen) -> void:
	super(p_screen)
	view = p_screen


func _ready() -> void:
	super()
	phase = view.phase
	run = Game.run
	phase.acted.connect(func(plan: ActionPlan) -> void: _acted[plan.action] = done_count(plan.action) + 1)
	watch_dialogs([view.poster_dialog, view.speech_dialog, view.confirm_dialog, view.district_dialog,
			view.event_dialog, view.outcome_panel])
	coach.set_extras([view.hover_card])
	_add_hints()


func is_idle() -> bool:
	return super() and not view.is_animating() and not phase.is_over()


func done_count(action: String) -> int:
	return _acted.get(action, 0)


func run_script() -> void:
	if phase.turn > 1:
		hints_on()
		return
	var start := run.current_location()

	await read(null, "Welcome to Spark",
			("You organise in secret, in a city that is angry but does not yet know who to blame. "
			+ "Talk to people, put up posters, recruit members, and keep out of sight of the police.\n\n"
			+ "This tutorial plays the first round and the Prepare phase after it. A full game has %d rounds.") % [
			Balance.ROUNDS])

	await read([view.anger_bar.get_parent(), view.consciousness_bar.get_parent()],
			"Anger and consciousness",
			("These bars are the whole city's. When %s is full, the city rises. Then %s decides how it ends: "
			+ "at %d or more (the line on the bar) it is a revolution; below that, the uprising is crushed.\n\n"
			+ "Anger alone is not enough. People must also understand why they are angry.") % [
			stat("Anger"), stat("Consciousness"), roundi(Balance.CONSCIOUSNESS_TO_WIN)])

	await read(view.stealth_bar.get_parent(), "Stealth",
			("How well you stay hidden. Talking and posting cost some, more where the police watch closely. "
			+ "If it runs out, you are found out and the game ends. Working a job wins some back."))

	await read(view.money_label.get_parent(), "Money, people, info",
			("[b]Money[/b] (Nuxt) pays for printing. [b]People[/b] are you and your members: they print the posters, "
			+ "and every member makes your posters stronger. [b]Info[/b] comes from talking and pays for ideas.\n\n"
			+ "A round has %d turns. Between rounds, in the Prepare phase, all this becomes new posters.") % [
			Balance.TURNS_PER_PHASE])

	await read(view.map_view, "The city",
			("Each circle is a district and the lines are roads. The icon is its type: elite (columns), "
			+ "industrial (factory), slum (shacks), education (mortarboard). Each type responds differently, "
			+ "and draws the police differently.\n\n"
			+ "The fill is %s: steel blue where the government holds it, rose where you do. "
			+ "Every district starts blue. Hover over a district to see its numbers; click it for details.") % [
			stat("influence")], "Next", {"width": 760.0})

	await read(city_spot(start.id), "You are here",
			"At [b]%s[/b], %s. %s" % [start.name, _type_name(start), DISTRICT_SENTENCE[start.district_type]])

	await read(view.talk_button.get_parent(), "Actions",
			("Each turn you have %d AP (action points). Every action costs AP: the number on its button. "
			+ "When you are done, END TURN. AP you don't use is lost.\n\n"
			+ "The next notes walk you through your first two turns.") % [Balance.AP_PER_TURN])

	var people_before := run.people
	var talks := done_count("talk")
	await ask(view.talk_button, "Talk",
			("Talk with people here. You gain info, and someone may join you as a member. "
			+ "It costs a little %s. (%d AP)") % [stat("stealth"), Balance.AP_COST["talk"]],
			func() -> bool: return done_count("talk") > talks)
	if run.people > people_before:
		await _explain_influence(start)
	else:
		await read(view.people_label, "No one joined this time",
				("Every TALK has a chance to recruit: the card you see when you hover over a district shows it. "
				+ "Members give you %s where they join, and make your posters stronger.") % [stat("influence")])

	var posts := done_count("post")
	await ask(view.post_button, "Put up a poster",
			("A poster stays up for a few turns and works on every END TURN: here, and a little in the "
			+ "districts next door. It costs %s now, and while it is up its visibility draws the police.\n\n"
			+ "“%s” builds consciousness. “%s” raises anger. "
			+ "“%s” turns anger into understanding.") % [stat("stealth"),
					_headline("who_profits"), _headline("wages_earned"), _headline("study_circle")],
			func() -> bool: return done_count("post") > posts)

	var target := _walk_target()
	var there := run.city.locations[target]
	var go_there := "Go to [b]%s[/b], %s. %s" % [there.name, _type_name(there), DISTRICT_SENTENCE[there.district_type]]
	while run.player_location != target:
		if view.is_walking():
			await ask(city_spot(target), "Walk",
					"The districts one road away are lit up. Click [b]%s[/b] on the map." % there.name,
					func() -> bool: return run.player_location == target or not view.is_walking())
		else:
			await ask(view.walk_button, "Walk", "Move along a road to a district next door. " + go_there,
					func() -> bool: return run.player_location == target or view.is_walking())

	await ask(view.end_turn_button, "End the turn",
			("On END TURN the city moves: consciousness and anger spread along the roads, your poster does "
			+ "its work, and the police patrols move."),
			func() -> bool: return phase.turn >= 2)
	await read([view.stealth_bar.get_parent(), view.anger_bar.get_parent(), view.consciousness_bar.get_parent()],
			"The city moved",
			("Every district pushed the city's bars: up where it is above %d consciousness or %d anger, "
			+ "down where it is below. Bigger districts push harder.\n\n"
			+ "One poster won't do it. It takes many, in many districts, over many turns.") % [
			roundi(Balance.CONSCIOUSNESS_NEUTRAL), roundi(Balance.ANGER_NEUTRAL)])

	var patrol := _nearest_patrol()
	if patrol != null:
		await read(city_spot(patrol.location_id), "The police",
				("A police patrol, at [b]%s[/b]. Patrols walk a beat you can't see, one road on each END TURN, "
				+ "and go where there is trouble.\n\n"
				+ "Where a patrol stands, TALK and POST cost ×%s %s. If one ends a turn where you are, it checks you: "
				+ "%s -%d. Below %d stealth, a check can end in arrest.") % [
				run.city.locations[patrol.location_id].name, number(Balance.PATROL_STEALTH_MULT), stat("stealth"),
				stat("Stealth"), roundi(run.stealth_loss(Balance.PATROL_CHECK_STEALTH)),
				roundi(Balance.ARREST_STEALTH_FROM)])

	var works := done_count("work")
	await ask(view.work_button, "Work",
			("Work a shift here: you earn this district's wage, and a job is good cover (%s +%d). "
			+ "It takes %d AP. Money pays for printing in the Prepare phase.") % [
			stat("Stealth"), roundi(Balance.WORK_STEALTH_RECOVERY), Balance.AP_COST["work"]],
			func() -> bool: return done_count("work") > works)

	var left := "You have %d AP left: TALK, POST or WALK on, then END TURN." % phase.ap
	if phase.ap <= 0:
		left = "Your AP is spent: END TURN."
	await read(view.talk_button.get_parent(), "Over to you",
			("That's the basics. %s\n\n"
			+ "The rest of round 1 is yours, up to turn %d. Notes still come up when something new happens.") % [
			left, Balance.TURNS_PER_PHASE])
	hints_on()


func _explain_influence(loc: Location) -> void:
	_influence_explained = true
	await read(city_spot(loc.id), "Someone joined",
			("A member gives you %s where they joined: the fill at %s has moved from blue toward rose. On every END TURN your members "
			+ "push it up, and the government pulls it back where surveillance is high.\n\n"
			+ "Influence makes your actions there stronger and safer. At full influence you can MOBILISE: "
			+ "your members call people into the streets.") % [stat("influence"), loc.name])


func _walk_target() -> int:
	var here := run.current_location()
	var best: int = here.neighbors[0]
	var best_score := -INF
	for id in here.neighbors:
		var loc := run.city.locations[id]
		var score := float(_roads_to_police(id))
		if loc.district_type in ["industrial", "slum"]:
			score += 10.0
		if score > best_score:
			best = id
			best_score = score
	return best


func _roads_to_police(location_id: int) -> int:
	var roads := run.city.road_distances(location_id)
	var nearest := 1000
	for patrol in run.patrols:
		nearest = mini(nearest, roads[patrol.location_id])
	return nearest


func _nearest_patrol() -> Patrol:
	var roads := run.city.road_distances(run.player_location)
	var nearest: Patrol = null
	for patrol in run.patrols:
		if nearest == null or roads[patrol.location_id] < roads[nearest.location_id]:
			nearest = patrol
	return nearest


func _type_name(loc: Location) -> String:
	var type_name: String = Balance.district(loc)["name"]
	return ("an " if type_name[0] in ["E", "I"] else "a ") + type_name


static func _headline(message_id: String) -> String:
	return Balance.MESSAGES[message_id]["headline"]


func city_spot(id: int) -> Callable:
	return func() -> Rect2:
		var map_view: MapView = view.map_view
		var at := map_view.global_position + map_view.to_screen(run.city.locations[id].pos)
		return Rect2(at.x - 66.0, at.y - MapView.RADIUS - 12.0, 132.0, MapView.RADIUS * 2.0 + 48.0)


func _add_hints() -> void:
	hint(func() -> bool: return view.speech_button.visible, func() -> void:
		await read(view.speech_button, "A crowd to speak to",
				("A crowd has gathered here. A SPEECH (%d AP) is a big push to consciousness or anger, here and "
				+ "next door. But you may be spotted (%s -%d), and the more surveillance here, the likelier.") % [
				Balance.AP_COST["speech"], stat("Stealth"), roundi(run.stealth_loss(Balance.SPEECH_SPOTTED_STEALTH))]))

	hint(func() -> bool: return _first_event() != null, func() -> void:
		var event := _first_event()
		var where := run.city.locations[event.location_id].name
		var go := "Go there and give" if event.location_id != run.player_location else "Give"
		await read(city_spot(event.location_id), "%s at %s" % [event.title, where],
				("Where anger runs high, the streets can fill. While this lasts, anger rises at %s every turn, "
				+ "and the nearest police patrol heads there.\n\n"
				+ "%s a SPEECH to the crowd before they go home: few things you can do are stronger.") % [
				where, go]))

	hint(func() -> bool: return view.mobilise_button.visible, func() -> void:
		await read(view.mobilise_button, "Mobilise",
				("Your influence here is full. MOBILISE (%d AP): your members call people into the streets, "
				+ "and an insurrection starts here at once. Once per district per game.") % [
				Balance.AP_COST["mobilise"]]))

	hint(func() -> bool: return run.condition_id != "normal", func() -> void:
		await read(view.condition_band, "Event conditions",
				("News changes the whole city for a few turns; now it is [b]%s[/b]. A condition can change "
				+ "prices, wages, recruiting and how fast you lose stealth. The band shows how many turns are "
				+ "left; hover over it for the details.") % [run.condition()["name"]]))

	hint(func() -> bool: return not _influence_explained and _members_somewhere() != null, func() -> void:
		await _explain_influence(_members_somewhere()))

	hint(func() -> bool: return run.stealth < Balance.ARREST_STEALTH_FROM, func() -> void:
		await read(view.stealth_bar.get_parent(), "Stealth is running low",
				("Below %d stealth a patrol check can end in arrest, and below %d a patrol comes after you. "
				+ "WORK to win some back, and keep a road between you and the patrols.") % [
				roundi(Balance.ARREST_STEALTH_FROM), roundi(Balance.CHASE_STEALTH_BELOW)]))

	hint(func() -> bool: return _patrol_next_door() != null, func() -> void:
		var patrol := _patrol_next_door()
		await read([city_spot(patrol.location_id), city_spot(run.player_location)], "A patrol close by",
				("A patrol is at [b]%s[/b], one road away. It may come here on END TURN and check you. "
				+ "Walk away, or keep your stealth high enough that a check can't end in arrest.") % [
				run.city.locations[patrol.location_id].name]))

	hint(func() -> bool: return run.posters.is_empty(), func() -> void:
		await read(view.post_button, "Out of posters",
				"You have no posters left. You print new ones in the Prepare phase; until then, TALK, WORK and move around."))

	hint(func() -> bool: return phase.turn == Balance.TURNS_PER_PHASE, func() -> void:
		await read(view.turn_label, "The last turn",
				"This is the last turn of round 1. After END TURN comes the Prepare phase."))


func _members_somewhere() -> Location:
	for loc in run.city.locations:
		if loc.members > 0:
			return loc
	return null


func _first_event() -> LocalEvent:
	for modifier in run.modifiers:
		if modifier is LocalEvent and not modifier.finished:
			return modifier
	return null


func _patrol_next_door() -> Patrol:
	for patrol in run.patrols:
		if run.city.are_neighbors(patrol.location_id, run.player_location):
			return patrol
	return null
