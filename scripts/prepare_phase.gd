class_name PreparePhase
extends RefCounted

signal changed
signal message(text: String)

var run: RunState
var event_id := ""
var event_location: Location
var reserved_members := 0
var copies_printed := 0


func _init(p_run: RunState) -> void:
	run = p_run


func begin() -> void:
	if run.members_next_prepare > 0:
		run.people += run.members_next_prepare
		say("%d member%s joined from last time's event work." % [
				run.members_next_prepare, "" if run.members_next_prepare == 1 else "s"])
		run.members_next_prepare = 0
	event_id = _due_event()
	event_location = run.current_location()
	changed.emit()


func say(text: String) -> void:
	message.emit(text)


func _due_event() -> String:
	for id: String in Balance.PREPARE_EVENTS:
		if not run.event_resolved(id):
			return id
	return ""


func event() -> Dictionary:
	return Balance.PREPARE_EVENTS[event_id]


func event_pending() -> bool:
	return not event_id.is_empty()


func choice_problem(index: int) -> String:
	var choice: Dictionary = event()["choices"][index]
	if run.money < choice.get("money", 0):
		return "Not enough money."
	if run.info < choice.get("info", 0):
		return "Not enough info."
	if run.people - reserved_members < choice.get("members", 0):
		return "Not enough members."
	return ""


func choice_takes_all_labour(index: int) -> bool:
	var members: int = event()["choices"][index].get("members", 0)
	return members > 0 and run.people - reserved_members - members <= 0


func choose(index: int) -> void:
	if not event_pending() or not choice_problem(index).is_empty():
		return
	var choice: Dictionary = event()["choices"][index]
	run.money -= choice.get("money", 0)
	run.info -= choice.get("info", 0)
	reserved_members += choice.get("members", 0)
	var loc := event_location
	loc.consciousness += choice.get("consciousness", 0.0)
	loc.anger += choice.get("anger", 0.0)
	loc.surveillance += choice.get("surveillance", 0.0)
	loc.clamp_stats()
	for flag: String in choice.get("flags", []):
		run.flags[flag] = true
	run.members_next_prepare += choice.get("members_next", 0)
	run.ledger.append({"event": event_id, "choice": index, "location": loc.id, "round": run.round_number})
	say("[b]%s[/b] at %s." % [choice["name"], loc.name])
	event_id = ""
	changed.emit()


func labour_capacity() -> int:
	return maxi(run.people - reserved_members, 0) * int(run.means()["copies"])


func labour_left() -> int:
	return maxi(labour_capacity() - copies_printed, 0)


func print_cost(design: PosterDesign, copies: int) -> int:
	return Balance.print_cost(design.format_id, design.glue_id, copies, run.condition())


func max_copies(design: PosterDesign) -> int:
	var per_copy := print_cost(design, 1)
	var affordable := run.money / per_copy if per_copy > 0 else labour_left()
	return mini(labour_left(), affordable)


func can_print_more() -> bool:
	return print_blocker().is_empty()


func print_blocker() -> String:
	if event_pending():
		return "the event isn't resolved yet"
	if labour_left() <= 0:
		if copies_printed > 0:
			return "your members' labour is used up"
		if reserved_members > 0:
			return "all your members are on event work"
		return "you have no members to print"
	if cheapest_copy() > run.money:
		return "you can't afford a single copy (the cheapest costs %d Nuxt)" % cheapest_copy()
	return ""


func cheapest_copy() -> int:
	var cheapest := -1
	for format_id: String in Balance.FORMATS:
		for glue_id: String in Balance.GLUES:
			var cost := Balance.print_cost(format_id, glue_id, 1, run.condition())
			if cheapest < 0 or cost < cheapest:
				cheapest = cost
	return cheapest


func print_problem(design: PosterDesign, copies: int) -> String:
	if event_pending():
		return "Resolve the event first."
	if design.message_id.is_empty() or not run.message_unlocked(design.message_id):
		return "Choose a message."
	if not design.perk_id.is_empty() and not run.perk_stash.has(design.perk_id):
		return "That idea has already been used."
	if copies < 1:
		return "Print at least one copy."
	if copies > labour_left():
		return "Not enough labour: %d cop%s left." % [labour_left(), "y" if labour_left() == 1 else "ies"]
	if print_cost(design, copies) > run.money:
		return "Not enough money."
	return ""


func print_run(design: PosterDesign, copies: int) -> Vector3:
	var stats := Balance.roll_print(design.target(), run.means_level, run.rng)
	var cost := print_cost(design, copies)
	run.money -= cost
	copies_printed += copies
	for i in copies:
		run.posters.append(design.make_poster(stats))
	if not design.perk_id.is_empty():
		run.perk_stash.erase(design.perk_id)
		design.perk_id = ""
	say("Printed %d × “%s” for %d Nuxt." % [copies, design.message()["headline"], cost])
	changed.emit()
	return stats


func pull_problem() -> String:
	if event_pending():
		return "Resolve the event first."
	if run.info < Balance.GACHA_COST:
		return "Needs %d info." % Balance.GACHA_COST
	return ""


func pull_perk() -> String:
	run.info -= Balance.GACHA_COST
	var perk_id := Perks.pull(run.rng)
	run.perk_stash.append(perk_id)
	var perk := Perks.get_perk(perk_id)
	say("Developed an idea: [b]%s[/b] (%s)." % [perk.title, perk.tier])
	changed.emit()
	return perk_id


func has_next_means() -> bool:
	return run.means_level + 1 < Balance.MEANS.size()


func next_means_price() -> int:
	return Balance.means_price(run.means_level + 1, run.condition())


func upgrade_problem() -> String:
	if event_pending():
		return "Resolve the event first."
	if not has_next_means():
		return "Already the best means."
	if next_means_price() > run.money:
		return "Not enough money."
	return ""


func upgrade_means() -> void:
	if not upgrade_problem().is_empty():
		return
	run.money -= next_means_price()
	run.means_level += 1
	say("Upgraded to [b]%s[/b]." % run.means()["name"])
	changed.emit()
