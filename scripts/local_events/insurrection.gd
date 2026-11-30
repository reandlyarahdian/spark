extends LocalEvent


static func chance(loc: Location, run: RunState) -> float:
	return Balance.insurrection_chance(loc) + run.insurrection_bonus_at(loc.id)


func _init(at: int) -> void:
	title = "Insurrection"
	description = "Crowds fill the streets. Give a SPEECH here before they go home."
	location_id = at
	turns_left = Balance.INSURRECTION_TURNS
	actions = ["speech"]
	color = Palette.ROSE


func details(run: RunState) -> PackedStringArray:
	return PackedStringArray([
		"[color=%s]Anger[/color] here  +%s / turn" % [
				Palette.hex(Palette.ANGER), str(Balance.INSURRECTION_ANGER)],
		"[color=%s]Surveillance[/color] here  +%s / turn, the police gather" % [
				Palette.hex(Palette.SURVEILLANCE), str(Balance.INSURRECTION_SURVEILLANCE)],
		"The nearest police patrol heads here and stays until it is over.",
		"SPEECH here (%d AP): a big push, but you may be spotted (stealth -%d). One speech, then the crowd disperses." % [
				Balance.AP_COST["speech"], roundi(run.stealth_loss(Balance.SPEECH_SPOTTED_STEALTH))],
	])


func modify_action(plan: ActionPlan, _phase: PropagatePhase) -> void:
	if plan.action == "speech" and plan.location.id == location_id:
		plan.use_up(self)
		plan.notes.append("The crowd disperses after your speech")


func on_turn_end(phase: PropagatePhase) -> void:
	var loc := phase.run.city.locations[location_id]
	loc.anger += Balance.INSURRECTION_ANGER
	loc.surveillance += Balance.INSURRECTION_SURVEILLANCE
	loc.clamp_stats()


func on_finished(phase: PropagatePhase) -> void:
	if turns_left == 0:
		phase.say("The insurrection in %s dies down." % phase.run.city.locations[location_id].name)
