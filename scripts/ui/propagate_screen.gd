class_name PropagateScreen
extends Control

@onready var consciousness_label: Label = %ConsciousnessLabel
@onready var consciousness_bar: GoalBar = %ConsciousnessBar
@onready var anger_bar: ProgressBar = %AngerBar
@onready var stealth_bar: ProgressBar = %StealthBar
@onready var money_label: Label = %MoneyLabel
@onready var people_label: Label = %PeopleLabel
@onready var info_label: Label = %InfoLabel
@onready var turn_label: Label = %TurnLabel
@onready var condition_band: PanelContainer = %ConditionBand
@onready var condition_label: RichTextLabel = %ConditionLabel

@onready var map_view: MapView = %MapView
@onready var log_label: RichTextLabel = %Log
@onready var hover_card: Control = %HoverCard
@onready var hover_title: Label = %HoverTitle
@onready var hover_stats: RichTextLabel = %HoverStats

@onready var talk_button: Button = %TalkButton
@onready var walk_button: Button = %WalkButton
@onready var post_button: Button = %PostButton
@onready var work_button: Button = %WorkButton
@onready var speech_button: Button = %SpeechButton
@onready var mobilise_button: Button = %MobiliseButton
@onready var ap_label: Label = %APLabel
@onready var active_label: Label = %ActiveLabel
@onready var end_turn_button: Button = %EndTurnButton
@onready var poster_dialog: PosterDialog = %PosterDialog
@onready var speech_dialog: SpeechDialog = %SpeechDialog
@onready var confirm_dialog: ConfirmDialog = %ConfirmDialog
@onready var district_dialog: DistrictDialog = %DistrictDialog
@onready var event_dialog: EventDialog = %EventDialog
@onready var turn_fx: TurnFx = %TurnFx
var dice_roller: DiceRoller

@onready var outcome_panel: Control = %OutcomePanel
@onready var outcome_title: Label = %OutcomeTitle
@onready var outcome_body: Label = %OutcomeBody
@onready var outcome_button: Button = %OutcomeButton

const LOG_LINES := 4
const BESIDE_CITY := MapView.RADIUS + 14.0

const ZOOM_OUT := MapView.ZOOM_MIN
const ZOOM_TIME := 0.35
const CHANGE_TIME := 1.0
const CHANGE_STAGGER := 0.08
const FLY_TIME := 0.75
const FLY_STAGGER := 0.06
const FLY_SPREAD := 26.0
const SKIP_SPEED := 4.0
const PATROL_TIME := 0.6

const ACTION_FLY_TIME := 0.7
const ACTION_STAGGER := 0.12
const ACTION_LINE := 17.0
const COUNT_TIME := 0.35
const VERDICT_TIME := 1.6
const VERDICT_SIZE := 22
const END_TITLE_TIME := 1.8

const HUD_STATS: Array[String] = ["money", "info", "people", "consciousness", "anger", "stealth"]
const ACTION_SOUNDS := {"walk": "walk", "talk": "talk", "post": "post", "work": "work", "speech": "speech",
		"mobilise": "mobilise"}
const BAR_PITCH_MAX_STEPS := 12

var phase: PropagatePhase
var _walking := false
var _hovered := -1
var _log_lines: Array[String] = []

var _animating := false
var _anim_tween: Tween
var _anim_speed := 1.0
var _pending_outcome := PropagatePhase.Outcome.NONE
var _new_condition := false
var _new_local_events: Array[LocalEvent] = []
var _new_patrols: Array[Patrol] = []

var _actual := {}
var _shown := {}
var _target := {}
var _holds := {}
var _count_tweens := {}
var _landed := {}


func _ready() -> void:
	phase = PropagatePhase.new(Game.run)
	phase.changed.connect(_refresh)
	phase.message.connect(_log)
	phase.ended.connect(_on_phase_ended)
	phase.condition_changed.connect(func(_id: String) -> void: _new_condition = true)
	phase.local_event_started.connect(func(event: LocalEvent) -> void: _new_local_events.append(event))
	phase.patrol_added.connect(func(patrol: Patrol) -> void: _new_patrols.append(patrol))
	phase.acted.connect(_on_acted)
	_actual = _hud_values()
	_shown = _actual.duplicate()
	_target = _actual.duplicate()

	map_view.city = Game.run.city
	var log_padding := StyleBoxEmpty.new()
	log_padding.content_margin_left = MapView.FRAME_BAND + 6.0
	log_padding.content_margin_bottom = MapView.FRAME_BAND + 4.0
	log_label.add_theme_stylebox_override("normal", log_padding)
	map_view.location_clicked.connect(_on_location_clicked)
	map_view.location_hovered.connect(_on_location_hovered)

	talk_button.pressed.connect(_on_talk_pressed)
	walk_button.toggled.connect(_set_walking)
	district_dialog.walk_requested.connect(_walk_to)
	district_dialog.visibility_changed.connect(_refresh_hover_card)
	post_button.pressed.connect(_on_post_pressed)
	work_button.pressed.connect(_on_work_pressed)
	speech_button.pressed.connect(_on_speech_pressed)
	mobilise_button.pressed.connect(_on_mobilise_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	poster_dialog.confirmed.connect(phase.post)
	speech_dialog.confirmed.connect(phase.speech)
	outcome_button.pressed.connect(_on_outcome_button_pressed)
	turn_fx.skip_requested.connect(_speed_up_animation)
	dice_roller = DiceRoller.new()
	dice_roller.name = "DiceRoller"
	add_child(dice_roller)

	consciousness_label.text = "Consciousness"
	consciousness_bar.goal = Balance.CONSCIOUSNESS_TO_WIN
	post_button.text = "POST (%d)" % Balance.AP_COST["post"]
	outcome_panel.hide()

	_log("[b]Round %d of %d begins.[/b] You are at %s." % [
		Game.run.round_number, Balance.ROUNDS, Game.run.current_location().name])
	phase.begin()
	if Game.run.tutorial:
		add_child(PropagateTutorial.new(self))


func is_walking() -> bool:
	return _walking


func is_animating() -> bool:
	return _animating or dice_roller.is_busy()


func _process(_delta: float) -> void:
	if hover_card.visible:
		_place_hover_card()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _walking:
		_set_walking(false)
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var run := Game.run
	var cond := run.condition()
	_actual = _hud_values()
	for key in HUD_STATS:
		if _holds.get(key, 0) == 0:
			_count_to(key, _actual[key])
	_show_hud()
	turn_label.text = "Round %d/%d  ·  Turn %d/%d" % [
		run.round_number, Balance.ROUNDS, mini(phase.turn, Balance.TURNS_PER_PHASE), Balance.TURNS_PER_PHASE]
	var turns_left := run.condition_turns_left
	var faint := Palette.hex(Color(Palette.SAND, 0.6))
	condition_label.text = "[center][color=%s]EVENT CONDITION[/color]   [b]%s[/b]   [color=%s]· %d turn%s left[/color][/center]" % [
			faint, cond["name"], faint, turns_left, "" if turns_left == 1 else "s"]
	condition_band.tooltip_text = cond["description"]
	ap_label.text = "AP : %d/%d" % [phase.ap, Balance.AP_PER_TURN]
	_refresh_active_label()

	var first_road: int = run.current_location().neighbors[0]
	talk_button.text = "TALK (%d)" % phase.plan_talk().ap_cost
	walk_button.text = "WALK (%d)" % phase.plan_walk(first_road).ap_cost
	work_button.text = "WORK (%d)" % phase.plan_work().ap_cost
	talk_button.disabled = not phase.can_talk()
	walk_button.disabled = not phase.can_walk()
	post_button.disabled = not phase.can_post_any()
	work_button.disabled = not phase.can_work()
	speech_button.visible = phase.event_allowing("speech") != null
	speech_button.text = "SPEECH (%d)" % phase.plan_speech(Balance.SPEECH_TONES.keys()[0]).ap_cost
	speech_button.disabled = not phase.can_speech_any()
	mobilise_button.visible = phase.mobilise_open(run.current_location())
	mobilise_button.text = "MOBILISE (%d)" % phase.plan_mobilise().ap_cost
	mobilise_button.disabled = not phase.can_mobilise()
	end_turn_button.disabled = phase.is_over()
	if walk_button.disabled and _walking:
		_set_walking(false)

	_refresh_map()
	_refresh_hover_card()


func _refresh_active_label() -> void:
	var lines := PackedStringArray()
	var tips := PackedStringArray()
	for group in _grouped(Game.run.modifiers_at(-1)):
		lines.append(group["status"])
		tips.append("%s: %s" % [group["title"], group["description"]])
	active_label.visible = not lines.is_empty()
	active_label.text = "\n".join(lines)
	active_label.tooltip_text = "\n".join(tips)


func _grouped(modifiers: Array[Modifier]) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var counts := {}
	for modifier in modifiers:
		var status := modifier.status()
		if not counts.has(status):
			counts[status] = 0
			groups.append({"status": status, "title": modifier.title, "description": modifier.description})
		counts[status] += 1
	for group in groups:
		if counts[group["status"]] > 1:
			group["status"] += "  ×%d" % counts[group["status"]]
	return groups


func _refresh_map() -> void:
	map_view.player_location = Game.run.player_location
	map_view.highlighted = _highlighted()
	var marked := {}
	var events := {}
	for modifier in Game.run.modifiers:
		if modifier is LocalEvent:
			events[modifier.location_id] = modifier.color
		elif modifier is PosterUp and not modifier.finished:
			marked[modifier.location_id] = marked.get(modifier.location_id, 0) + 1
	map_view.marked = marked
	map_view.events = events
	var patrols: Array[Dictionary] = []
	for patrol in Game.run.patrols:
		patrols.append({"at": patrol.location_id, "from": patrol.came_from,
				"chasing": patrol.task == Patrol.Task.CHASE})
	map_view.patrols = patrols


func _refresh_hover_card() -> void:
	if _hovered < 0 or district_dialog.visible:
		hover_card.hide()
		return
	var run := Game.run
	var loc := run.city.locations[_hovered]

	var details := "" if _walking else _colored(" · click for details", Palette.TEXT_DIM)
	var where := _colored("Far away", Palette.TEXT_DIM) + details
	if _hovered == run.player_location:
		where = _colored("You are here", Palette.PLAYER) + details
	elif run.city.are_neighbors(_hovered, run.player_location):
		if not _walking:
			where = _colored("One road away", Palette.TEXT_DIM) + details
		elif phase.can_walk_to(_hovered):
			where = _colored("Click to walk here", MapView.COLOR_REACHABLE)
			var walk_stealth := phase.plan_walk(_hovered).stealth_change
			if walk_stealth < 0.0:
				where += _colored(" · the patrol stops you: Stealth %+.0f" % walk_stealth, Palette.ROSE)
		else:
			where = _colored("One road away · not enough AP to walk", Palette.TEXT_DIM)

	hover_title.text = loc.name
	var lines := PackedStringArray([
		where,
		_district_text(loc),
		"Population  %s" % _thousands(loc.population),
		_stat_line("Consciousness", loc.consciousness, Palette.CONSCIOUSNESS),
		_stat_line("Anger", loc.anger, Palette.ANGER),
		_stat_line("Surveillance", loc.surveillance, Palette.SURVEILLANCE),
		_influence_lines(loc),
		"Wage  %d Nuxt" % phase.wage_at(loc),
		"Recruit chance  %d%%" % roundi(phase.recruit_chance(loc) * 100.0),
	])
	lines.append_array(_situation_lines(loc))
	hover_stats.text = "\n".join(lines)
	hover_card.show()
	_place_hover_card()


func _situation_lines(loc: Location) -> PackedStringArray:
	var run := Game.run
	var lines := PackedStringArray()
	if loc.mobilised:
		lines.append(_colored("Your members here have mobilised (once per run).", Palette.TEXT_DIM))
	elif loc.influence_full():
		lines.append(_colored("Influence full: you can MOBILISE here.", Palette.INFLUENCE))
	lines.append_array(_patrol_lines(loc))
	var posters_up: Array[Modifier] = []
	for modifier in run.modifiers_at(loc.id):
		if modifier is LocalEvent:
			lines.append("[b]%s[/b]\n%s" % [_colored(modifier.status(), modifier.color), modifier.description])
		else:
			posters_up.append(modifier)
	for group in _grouped(posters_up):
		lines.append("%s\n[color=%s]%s[/color]" % [
				_colored(group["status"], Palette.GOAL), Palette.hex(Palette.TEXT_DIM), group["description"]])
	var road_names := PackedStringArray()
	for neighbor_id in loc.neighbors:
		road_names.append(run.city.locations[neighbor_id].name)
	lines.append("[color=%s]Roads to %s[/color]" % [Palette.hex(Palette.TEXT_DIM), ", ".join(road_names)])
	return lines


func _district_text(loc: Location) -> String:
	var type := Balance.district(loc)
	var parts := PackedStringArray()
	var response := PackedStringArray()
	for stat: String in ["consciousness", "anger"]:
		if type[stat] != 1.0:
			response.append("%s ×%s" % [stat, _times(type[stat])])
	if not response.is_empty():
		parts.append("Posters and speeches: " + ", ".join(response))
	if type["recruit"] != 1.0:
		parts.append("Recruit chance ×%s" % _times(type["recruit"]))
	match type["police"]:
		"attract":
			parts.append("Draws the police")
		"avoid":
			parts.append("The police stay away")
	return "[b]%s[/b]\n%s" % [type["name"], _colored(" · ".join(parts), Palette.TEXT_DIM)]


static func _times(value: float) -> String:
	return str(value).trim_suffix(".0")


func _patrol_lines(loc: Location) -> PackedStringArray:
	var lines := PackedStringArray()
	if Game.run.patrol_at(loc.id) != null:
		lines.append("[b]%s[/b]\nTALK and POST here cost ×%s stealth.\nIf a patrol checks you on END TURN: %s." % [
				_colored("Police patrol here", Palette.SURVEILLANCE), str(Balance.PATROL_STEALTH_MULT).trim_suffix(".0"),
				_check_text()])
		var cond := Game.run.condition()
		if phase.patrols_hold():
			var hold := "%s: it holds its post here." % cond["name"]
			var walk_in := Game.run.stealth_loss(Balance.patrol_walk_in_stealth(cond))
			if walk_in > 0.0 and loc.id != Game.run.player_location:
				hold += " Walking in costs %s -%d." % [_colored("Stealth", Palette.STEALTH), roundi(walk_in)]
			lines.append(_colored(hold, Palette.ROSE))
	var chaser := phase.chaser()
	if chaser != null and chaser.location_id == loc.id:
		lines.append("[b]%s[/b]\nYour stealth is below %d. On END TURN it moves one road toward wherever you are." % [
				_colored("This patrol is after you", Palette.ROSE), roundi(Balance.CHASE_STEALTH_BELOW)])
	return lines


func _check_text() -> String:
	var check := phase.check_preview()
	var text := "%s -%d" % [_colored("Stealth", Palette.STEALTH), roundi(check["stealth"])]
	if check["chance"] > 0.0:
		text += ", arrest chance %d%% (dice: %s)" % [roundi(check["chance"] * 100.0), Dice.rule_at_most(check["chance"])]
	return text


func _stat_line(label: String, value: float, color: Color) -> String:
	return "[color=%s]%s[/color]  %d" % [Palette.hex(color), label, roundi(value)]


func _influence_lines(loc: Location) -> String:
	var yours := roundi(loc.influence)
	var line := "Influence  %s · %s" % [_colored("You %d" % yours, Palette.INFLUENCE),
			_colored("Government %d" % (roundi(Balance.STAT_MAX) - yours), Palette.GOVERNMENT)]
	if loc.members <= 0:
		return line
	return line + "\n    " + _influence_detail(loc)


func _influence_detail(loc: Location) -> String:
	var trend := Balance.influence_trend(loc, phase.run.organise_mult_at(loc.id))
	var detail := "%d member%s, " % [loc.members, "" if loc.members == 1 else "s"]
	if absf(trend) >= 0.05:
		detail += "%+.1f influence per turn" % trend
	elif loc.influence_full():
		detail += "influence holding"
	else:
		detail += "recruit more to win more influence"
	return _colored(detail, Palette.TEXT_DIM)


static func _thousands(value: int) -> String:
	var digits := str(value)
	var grouped := ""
	while digits.length() > 3:
		grouped = "," + digits.right(3) + grouped
		digits = digits.left(digits.length() - 3)
	return digits + grouped


func _place_hover_card() -> void:
	if _hovered < 0:
		return
	var anchor := _city_point(_hovered)
	var card_size := hover_card.get_combined_minimum_size()
	var pos := Vector2(anchor.x + BESIDE_CITY, anchor.y - card_size.y / 2.0)
	if _card_goes_left(anchor):
		pos.x = anchor.x - BESIDE_CITY - card_size.x
	pos.y = clampf(pos.y, 8.0, size.y - card_size.y - 8.0)
	hover_card.size = card_size
	hover_card.global_position = pos


func _card_goes_left(anchor: Vector2) -> bool:
	return anchor.x + BESIDE_CITY + hover_card.get_combined_minimum_size().x > size.x - 8.0


func _log(text: String) -> void:
	_log_lines.append("[color=%s]R%d T%d[/color]  %s" % [
		Palette.hex(Palette.TEXT_DIM), Game.run.round_number, phase.turn, text])
	if _log_lines.size() > LOG_LINES:
		_log_lines.pop_front()
	var shown := PackedStringArray()
	for i in _log_lines.size():
		var newest := i == _log_lines.size() - 1
		shown.append(_log_lines[i] if newest else "[color=%s]%s[/color]" % [Palette.hex(Palette.TEXT_DIM), _log_lines[i]])
	log_label.text = "\n".join(shown)


func _set_walking(on: bool) -> void:
	_walking = on
	walk_button.set_pressed_no_signal(on)
	_refresh_map()
	_refresh_hover_card()
	if on:
		_log("Pick a location connected to yours. Esc or WALK again to cancel.")


func _on_location_clicked(id: int) -> void:
	if _animating or id < 0:
		return
	var run := Game.run
	if not _walking:
		Sfx.play("click")
		_open_district(id)
	elif phase.can_walk_to(id):
		_walk_to(id)
	elif run.city.are_neighbors(id, run.player_location):
		_log("Not enough AP left this turn to walk to %s." % run.city.locations[id].name)
	elif id != run.player_location:
		_log("No road from here to %s." % run.city.locations[id].name)


func _highlighted() -> Array:
	return Game.run.current_location().neighbors if _walking else []


func _open_district(id: int) -> void:
	var run := Game.run
	var loc := run.city.locations[id]
	var neighbor := run.city.are_neighbors(id, run.player_location)

	var where := _colored("Far away", Palette.TEXT_DIM)
	if id == run.player_location:
		where = _colored("You are here", Palette.PLAYER)
	elif neighbor:
		where = _colored("One road away", Palette.TEXT_DIM)
	var government := Balance.STAT_MAX - loc.influence
	var stats: Array[Dictionary] = [
		_bar_stat("Consciousness", loc.consciousness, Palette.CONSCIOUSNESS),
		_bar_stat("Anger", loc.anger, Palette.ANGER),
		_bar_stat("Surveillance", loc.surveillance, Palette.SURVEILLANCE),
		{"label": "Influence", "value": loc.influence, "color": Palette.INFLUENCE, "track": Palette.GOVERNMENT,
			"text": "%s · %s" % [_colored("You %d" % roundi(loc.influence), Palette.INFLUENCE),
					_colored("Gov %d" % roundi(government), Palette.GOVERNMENT)]},
	]

	var lines := PackedStringArray()
	if loc.members > 0:
		lines.append(_influence_detail(loc))
	lines.append("Population  %s     Wage  %d Nuxt     Recruit chance  %d%%" % [
			_thousands(loc.population), phase.wage_at(loc), roundi(phase.recruit_chance(loc) * 100.0)])
	lines.append_array(_situation_lines(loc))

	var walk_text := ""
	var walk_blocked := ""
	if neighbor and not phase.is_over():
		var plan := phase.plan_walk(id)
		lines.append("")
		lines.append_array(PackedStringArray(_notes(plan)))
		lines.append(_ap_line(plan))
		if plan.stealth_change < 0.0:
			lines.append("%s  %+.0f" % [_colored("Stealth", Palette.STEALTH), plan.stealth_change])
		walk_text = "WALK HERE (%d)" % plan.ap_cost
		if not phase.can_walk_to(id):
			walk_blocked = "Not enough AP left this turn."

	district_dialog.open(id, loc.name, where + "\n" + _district_text(loc), stats, "\n".join(lines),
			walk_text, walk_blocked)


static func _bar_stat(label: String, value: float, color: Color) -> Dictionary:
	return {"label": label, "value": value, "color": color, "text": "[b]%d[/b]" % roundi(value)}


func _on_location_hovered(id: int) -> void:
	_hovered = id
	_refresh_hover_card()


func _walk_to(id: int) -> void:
	_set_walking(false)
	phase.walk(id)


func _on_talk_pressed() -> void:
	_set_walking(false)
	var plan := phase.plan_talk()
	confirm_dialog.ask("Talk with people at %s?" % plan.location.name, _lines(_notes(plan) + [
		_ap_line(plan),
		"Info  +%d" % plan.info,
		"Chance someone joins you  %d%%%s" % [roundi(plan.recruit_chance * 100.0),
				"" if plan.recruit_chance <= 0.0 else "  (dice: %s · %s here %+d)" % [
				Dice.rule_at_least(plan.recruit_chance), _colored("Influence", Palette.INFLUENCE),
				roundi(Balance.member_influence(plan.location.population))]],
		"%s  %+.1f" % [_colored("Stealth", Palette.STEALTH), plan.stealth_change],
	]), "Talk", phase.talk)


func _on_work_pressed() -> void:
	_set_walking(false)
	var plan := phase.plan_work()
	confirm_dialog.ask("Work a shift at %s?" % plan.location.name, _lines(_notes(plan) + [
		_ap_line(plan),
		"Money  +%d Nuxt" % plan.money,
		"%s  %+.0f  (keeping a cover)" % [_colored("Stealth", Palette.STEALTH), plan.stealth_change],
	]), "Work", phase.work)


func _on_end_turn_pressed() -> void:
	if _animating:
		return
	_set_walking(false)
	var free_walk := phase.ap < Balance.AP_COST["walk"] and phase.can_walk()
	if phase.ap <= 0 and not free_walk:
		_end_turn()
		return
	var lines := []
	if phase.patrols_hold() and Game.run.patrol_at(Game.run.player_location) != null:
		var check := phase.check_preview()
		lines.append(_colored("[b]The police patrol here holds its post: it will check you.[/b]", Palette.ROSE))
		lines.append("It checks you: " + _check_text() + (
				"  (arrested = game over)" if check["chance"] > 0.0 else ""))
	elif phase.chaser_reaches(Game.run.player_location):
		var check := phase.check_preview()
		lines.append(_colored("[b]The patrol after you is within one road of %s: it will reach you.[/b]" % [
				Game.run.current_location().name], Palette.ROSE))
		lines.append("It checks you: " + _check_text() + (
				"  (arrested = game over)" if check["chance"] > 0.0 else ""))
	elif phase.patrol_within_reach(Game.run.player_location):
		var check := phase.check_preview()
		lines.append(_colored("[b]A police patrol is within one road of %s.[/b]" % [
				Game.run.current_location().name], Palette.ROSE))
		lines.append("If one ends up here, it checks you: " + _check_text() + (
				"  (arrested = game over)" if check["chance"] > 0.0 else
				"  (no arrest risk while stealth stays at %d or more)" % roundi(Balance.ARREST_STEALTH_FROM)))
	if phase.ap > 0:
		lines.append("You still have [b]%d AP[/b]. Unused AP is lost." % phase.ap)
	elif free_walk:
		lines.append("You can still [b]walk for free[/b]. It is lost at the end of the turn.")
	lines.append_array([
		("[color=%s]Ending the turn spreads consciousness and anger along the roads. "
				+ "Locations above %d consciousness / %d anger push the global bars up, those below "
				+ "pull them down. Then the government reacts.[/color]") % [
				Palette.hex(Palette.TEXT_DIM), roundi(Balance.CONSCIOUSNESS_NEUTRAL), roundi(Balance.ANGER_NEUTRAL)],
	])
	var cond := Game.run.condition()
	if cond["stealth_drain"] > 0.0:
		lines.append("%s:  %s -%d" % [
			cond["name"], _colored("Stealth", Palette.STEALTH), roundi(Game.run.stealth_loss(cond["stealth_drain"]))])
	var stolen := Balance.money_theft(Game.run.money, cond)
	if stolen > 0:
		lines.append("%s:  Money -%d Nuxt" % [cond["name"], stolen])
	confirm_dialog.ask("End turn %d?" % phase.turn, _lines(lines), "End turn", _end_turn)


func _ap_line(plan: ActionPlan) -> String:
	return "Costs [b]%d AP[/b]  (%d left after)" % [plan.ap_cost, phase.ap - plan.ap_cost]


func _notes(plan: ActionPlan) -> Array:
	var lines := []
	for warning in plan.warnings:
		lines.append(_colored(warning, Palette.ROSE))
	for note in plan.notes:
		lines.append(_colored(note, Palette.GOAL))
	return lines


func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [Palette.hex(color), text]


func _lines(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines))


func _on_post_pressed() -> void:
	_set_walking(false)
	poster_dialog.open(phase)


func _on_speech_pressed() -> void:
	_set_walking(false)
	speech_dialog.open(phase)


func _on_mobilise_pressed() -> void:
	_set_walking(false)
	var plan := phase.plan_mobilise()
	var event: LocalEvent = plan.grants[0]
	var lines := _notes(plan) + [
		_ap_line(plan),
		"Starts [b]%s[/b] here now:" % _colored(event.title, event.color),
	]
	lines.append_array(event.details(Game.run))
	lines.append(_colored("Lasts %d turns. You can mobilise here only once per run." % event.turns_left,
			Palette.TEXT_DIM))
	confirm_dialog.ask("Mobilise your members at %s?" % plan.location.name, _lines(lines),
			"Mobilise", phase.mobilise)


func _hud_values() -> Dictionary:
	var run := Game.run
	return {
		"money": float(run.money),
		"info": float(run.info),
		"people": float(run.people),
		"consciousness": run.consciousness,
		"anger": run.anger,
		"stealth": run.stealth,
	}


func _show_hud() -> void:
	money_label.text = "Money : %d Nuxt" % roundi(_shown["money"])
	info_label.text = "Info : %d" % roundi(_shown["info"])
	people_label.text = "People : %d" % roundi(_shown["people"])
	consciousness_bar.value = _shown["consciousness"]
	anger_bar.value = _shown["anger"]
	stealth_bar.value = _shown["stealth"]


func _on_acted(plan: ActionPlan) -> void:
	if ACTION_SOUNDS.has(plan.action):
		Sfx.play(ACTION_SOUNDS[plan.action])
	var now := _hud_values()
	var amounts := {}
	for key in HUD_STATS:
		amounts[key] = now[key] - _actual[key]
	_actual = now
	if plan.roll != null:
		for key in HUD_STATS:
			_hold(key)
		await _throw_for(plan)
	_landed.clear()
	var from := _city_point(plan.location.id) + Vector2(0, -MapView.RADIUS - 14.0)
	var i := 0
	for key in HUD_STATS:
		var amount: float = amounts[key]
		if absf(amount) < 0.05:
			continue
		_fly_to_hud(key, amount, _hud_text(key, amount), from + Vector2(0, -ACTION_LINE * i),
				i * ACTION_STAGGER, ACTION_FLY_TIME)
		i += 1
	if plan.roll != null:
		for key in HUD_STATS:
			_release(key)
	if plan.action == "mobilise":
		event_dialog.announce_local(plan.grants[0], Game.run.city, false)
	if plan.risk_chance > 0.0:
		turn_fx.rise("SPOTTED!" if plan.risk_hit else "Unseen",
				Palette.ANGER if plan.risk_hit else Palette.TEXT,
				_city_point(plan.location.id), 0.0, VERDICT_TIME, VERDICT_SIZE)


func _throw_for(plan: ActionPlan) -> void:
	match plan.action:
		"speech":
			await dice_roller.throw(plan.roll, "Speech at %s" % plan.location.name,
					"Spotted", "SPOTTED!", "Unseen", false)
		"talk":
			await dice_roller.throw(plan.roll, "Talk at %s" % plan.location.name,
					"Someone joins", "Someone joined!", "No one joined", true)


func _fly_to_hud(key: String, amount: float, text: String, from: Vector2, delay: float,
		duration: float) -> void:
	_hold(key)
	turn_fx.fly(text, _hud_color(key), from, _hud_point(key), delay, duration,
			_land.bind(key, amount), Sfx.play.bind("to_bar"))


func _land(key: String, amount: float) -> void:
	if key == "money":
		Sfx.play("bar_money")
	else:
		Sfx.play("bar_number", _bar_pitch(key, amount))
	_count_to(key, _target[key] + amount)
	_release(key)


func _bar_pitch(key: String, amount: float) -> float:
	var counts: Vector2i = _landed.get(key, Vector2i.ZERO)
	var semitones := 0
	if amount > 0.0:
		counts.x += 1
		semitones = mini(counts.x, BAR_PITCH_MAX_STEPS)
	else:
		counts.y += 1
		semitones = -mini(counts.y, BAR_PITCH_MAX_STEPS)
	_landed[key] = counts
	return pow(2.0, semitones / 12.0)


func _hold(key: String) -> void:
	_holds[key] = _holds.get(key, 0) + 1


func _release(key: String) -> void:
	_holds[key] -= 1
	if _holds[key] == 0:
		_count_to(key, _actual[key])


func _count_to(key: String, value: float) -> void:
	if is_equal_approx(_target[key], value):
		return
	_target[key] = value
	var running: Tween = _count_tweens.get(key)
	if running and running.is_valid():
		running.kill()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.set_speed_scale(turn_fx.speed)
	tween.tween_method(_set_shown.bind(key), _shown[key], value, COUNT_TIME)
	_count_tweens[key] = tween


func _set_shown(value: float, key: String) -> void:
	_shown[key] = value
	_show_hud()


func _hud_text(key: String, amount: float) -> String:
	var number := ("%+d" % roundi(amount)) if is_equal_approx(amount, roundf(amount)) else ("%+.1f" % amount)
	match key:
		"money":
			return "%s Nuxt" % number
		"consciousness":
			return "C %s" % number
		"anger":
			return "A %s" % number
	return "%s %s" % [key.capitalize(), number]


func _hud_color(key: String) -> Color:
	match key:
		"consciousness":
			return Palette.CONSCIOUSNESS
		"anger":
			return Palette.ANGER
		"stealth":
			return Palette.STEALTH
	return Palette.TEXT


func _hud_point(key: String) -> Vector2:
	match key:
		"consciousness":
			return _bar_point(consciousness_bar, _target[key])
		"anger":
			return _bar_point(anger_bar, _target[key])
		"stealth":
			return _bar_point(stealth_bar, _target[key])
		"money":
			return _label_point(money_label)
		"info":
			return _label_point(info_label)
	return _label_point(people_label)


func _label_point(label: Label) -> Vector2:
	var text := label.text
	var end := text.length()
	while end > 0 and not text[end - 1].is_valid_int():
		end -= 1
	var font := label.get_theme_font("font")
	var width := font.get_string_size(text.left(end), HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size("font_size")).x
	var rect := label.get_global_rect()
	return Vector2(rect.position.x + width, rect.get_center().y)


func _end_turn() -> void:
	if _animating or phase.is_over():
		return
	_animating = true
	_set_walking(false)
	_hovered = -1
	_refresh_hover_card()
	_anim_speed = 1.0
	turn_fx.speed = 1.0
	turn_fx.blocking = true

	var run := Game.run
	_hold("consciousness")
	_hold("anger")
	_hold("stealth")
	var before := {}
	for loc in run.city.locations:
		before[loc.id] = Vector2(loc.consciousness, loc.anger)
	map_view.morph_from = before
	map_view.morph_delay = {}
	map_view.morph_clock = 0.0
	_new_condition = false
	_new_local_events.clear()
	_new_patrols.clear()
	var chaser_before := phase.chaser()

	phase.end_turn()
	_count_to("stealth", run.stealth + phase.last_check.get("stealth", 0.0))
	map_view.patrol_clock = 0.0
	await _play_turn_animation()
	map_view.patrol_clock = 1.0

	map_view.morph_from = {}
	turn_fx.blocking = false
	turn_fx.speed = 1.0
	_animating = false
	_release("consciousness")
	_release("anger")
	_release("stealth")
	_refresh()

	var game_over := _pending_outcome not in [PropagatePhase.Outcome.NONE, PropagatePhase.Outcome.PHASE_COMPLETE]
	if _new_condition and not game_over:
		event_dialog.announce(Game.run.condition_id, Game.run.condition_turns_left)
		await event_dialog.wait_dismissed()
	_new_condition = false
	if not game_over:
		for event in _new_local_events:
			event_dialog.announce_local(event, Game.run.city)
			await event_dialog.wait_dismissed()
		for patrol in _new_patrols:
			_announce_patrol(patrol)
			await event_dialog.wait_dismissed()
		if phase.chaser() != null and chaser_before == null:
			_announce_chase(phase.chaser())
			await event_dialog.wait_dismissed()
	_new_local_events.clear()
	_new_patrols.clear()

	if _pending_outcome != PropagatePhase.Outcome.NONE:
		_show_outcome(_pending_outcome)
		_pending_outcome = PropagatePhase.Outcome.NONE


func _play_turn_animation() -> void:
	Sfx.play("zoom_out")
	await _animate(map_view, "zoom", ZOOM_OUT, ZOOM_TIME)

	var order := _top_to_bottom(phase.last_tick)

	var delays := {}
	for i in order.size():
		delays[order[i]["id"]] = i * CHANGE_STAGGER
	map_view.morph_delay = delays
	map_view.morph_duration = CHANGE_TIME * 0.5
	var morph_end := (order.size() - 1) * CHANGE_STAGGER + map_view.morph_duration
	_animate(map_view, "morph_clock", morph_end, morph_end, Tween.TRANS_LINEAR)
	for i in order.size():
		var change: Vector2 = order[i]["change"]
		var top := _city_point(order[i]["id"]) + Vector2(0, -MapView.RADIUS * ZOOM_OUT - 22.0)
		var delay := i * CHANGE_STAGGER
		var tick := Sfx.play.bind("city_number")
		if absf(change.y) >= 0.05:
			turn_fx.rise("A %+.1f" % change.y, Palette.ANGER, top, delay, CHANGE_TIME, TurnFx.FONT_SIZE, tick)
			tick = Callable()
		if absf(change.x) >= 0.05:
			turn_fx.rise("C %+.1f" % change.x, Palette.CONSCIOUSNESS, top + Vector2(0, -17), delay, CHANGE_TIME,
					TurnFx.FONT_SIZE, tick)
	await turn_fx.wait()

	_landed.clear()
	for i in order.size():
		var contribution: Vector2 = order[i]["contribution"]
		var from := _city_point(order[i]["id"])
		var delay := i * FLY_STAGGER
		if absf(contribution.x) >= 0.005:
			_fly_to_hud("consciousness", contribution.x, "%+.2f" % contribution.x,
					from + Vector2(-FLY_SPREAD, 0), delay, FLY_TIME)
		if absf(contribution.y) >= 0.005:
			_fly_to_hud("anger", contribution.y, "%+.2f" % contribution.y,
					from + Vector2(FLY_SPREAD, 0), delay, FLY_TIME)
	await turn_fx.wait()

	await _animate(map_view, "patrol_clock", 1.0, PATROL_TIME)
	for entry in phase.last_member_rolls:
		await dice_roller.throw(entry["roll"], "Police patrol at %s" % Game.run.city.locations[entry["location"]].name,
				"A member is arrested", "Member arrested", "No arrests", false, _anim_speed)
	_landed.clear()
	var check := phase.last_check
	if not check.is_empty():
		var top := _city_point(check["location"]) + Vector2(0, -MapView.RADIUS * ZOOM_OUT - 22.0)
		turn_fx.rise("Checked", Palette.SURVEILLANCE, top, 0.0, CHANGE_TIME * 1.4)
		var lost: float = check["stealth"]
		if lost >= 0.5:
			_fly_to_hud("stealth", -lost, "Stealth -%d" % roundi(lost), top + Vector2(0, 18.0),
					CHANGE_TIME * 0.35, FLY_TIME)
		await turn_fx.wait()
		if check["roll"] != null:
			await dice_roller.throw(check["roll"], "Police check at %s" % Game.run.city.locations[check["location"]].name,
					"Arrested", "ARRESTED", "Let go", false, _anim_speed)
			if check["arrested"]:
				turn_fx.rise("Arrested!", Palette.SURVEILLANCE, top, 0.0, CHANGE_TIME * 1.4)
				await turn_fx.wait()

	Sfx.play("zoom_in")
	await _animate(map_view, "zoom", 1.0, ZOOM_TIME)


func _announce_patrol(patrol: Patrol) -> void:
	var run := Game.run
	Sfx.play("police")
	event_dialog.announce_text("POLICE", "New patrol from %s" % run.city.locations[patrol.location_id].name,
			"\n".join(PackedStringArray([
		"The city is angry (anger %d), so the police put another patrol on the streets. Patrols out: %d." % [
				roundi(run.anger), run.patrols.size()],
		"",
		"Where a patrol stands, TALK and POST cost ×%s stealth." % str(Balance.PATROL_STEALTH_MULT).trim_suffix(".0"),
		"Where it arrives on END TURN: %s +%s, and a %d%% chance a member recruited there is arrested." % [
				_colored("Surveillance", Palette.SURVEILLANCE), str(Balance.PATROL_SURVEILLANCE).trim_suffix(".0"),
				roundi(Balance.member_arrest_chance() * 100.0)],
		"If you are there, it checks you: %s -%d. Below %d stealth you may be arrested, and the game ends." % [
				_colored("Stealth", Palette.STEALTH), roundi(run.stealth_loss(Balance.PATROL_CHECK_STEALTH)),
				roundi(Balance.ARREST_STEALTH_FROM)],
		"",
		_colored(("Patrols walk a beat of a few locations. They leave it for an insurrection, for you when "
				+ "your stealth is below %d, and for places with high anger, posters or noise you made.") % [
				roundi(Balance.CHASE_STEALTH_BELOW)], Palette.TEXT_DIM),
	])))


func _announce_chase(patrol: Patrol) -> void:
	var run := Game.run
	Sfx.play("police")
	event_dialog.announce_text("POLICE", "A patrol is after you", "\n".join(PackedStringArray([
		"Your stealth is below %d, so the police know who to look for. The patrol at %s is after you." % [
				roundi(Balance.CHASE_STEALTH_BELOW), run.city.locations[patrol.location_id].name],
		"",
		"On every END TURN it moves one road toward wherever you are. If it reaches you, it checks you: %s." % [
				_check_text()],
		"Stay two roads away from it, or raise your stealth to %d to lose it." % roundi(Balance.CHASE_STEALTH_BELOW),
		"",
		_colored("It has a rose halo on the map. An insurrection can call it away.", Palette.TEXT_DIM),
	])))


func _top_to_bottom(entries: Array[Dictionary]) -> Array[Dictionary]:
	var locations := Game.run.city.locations
	var sorted: Array[Dictionary] = entries.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := locations[a["id"]].pos
		var pb := locations[b["id"]].pos
		return pa.x < pb.x if is_equal_approx(pa.y, pb.y) else pa.y < pb.y)
	return sorted


func _animate(object: Object, property: String, value: Variant, duration: float,
		transition := Tween.TRANS_SINE) -> void:
	_anim_tween = create_tween().set_trans(transition).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.set_speed_scale(_anim_speed)
	_anim_tween.tween_property(object, property, value, duration)
	await _anim_tween.finished


func _speed_up_animation() -> void:
	_anim_speed = SKIP_SPEED
	turn_fx.speed = SKIP_SPEED
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.set_speed_scale(SKIP_SPEED)


func _city_point(id: int) -> Vector2:
	return map_view.global_position + map_view.to_screen(Game.run.city.locations[id].pos)


func _bar_point(bar: ProgressBar, value: float) -> Vector2:
	var rect := bar.get_global_rect()
	return Vector2(rect.position.x + rect.size.x * clampf(value / bar.max_value, 0.0, 1.0), rect.get_center().y)


func _on_phase_ended(outcome: PropagatePhase.Outcome) -> void:
	if _animating:
		_pending_outcome = outcome
		return
	_set_walking(false)
	if dice_roller.is_busy():
		await dice_roller.wait()
		await get_tree().process_frame
	await turn_fx.wait()
	await get_tree().create_timer(COUNT_TIME).timeout
	_show_outcome(outcome)


func _show_outcome(outcome: PropagatePhase.Outcome) -> void:
	_set_walking(false)
	var run := Game.run
	outcome_button.text = "Main menu"
	var card_title := ""
	var card_subtitle := ""
	match outcome:
		PropagatePhase.Outcome.PHASE_COMPLETE:
			var report := run.last_propagate_report
			outcome_title.text = "Round %d complete" % run.round_number
			outcome_body.text = ("Money earned: %d Nuxt\nInfo gathered: %d\nPeople recruited: %d\n%sPosters put up: %d\n%s\n"
					+ "Next: the Prepare phase, where money, info and people become new posters. "
					+ "+%d stealth before the next round.") % [
					report["money"], report["info"], report["recruits"],
					"Members arrested: %d\n" % report["members_lost"] if report["members_lost"] > 0 else "",
					report["posts"],
					"Police checks: %d\n" % report["checks"] if report["checks"] > 0 else "",
					roundi(Balance.STEALTH_RECOVERY_BETWEEN_ROUNDS)]
			outcome_button.text = "Continue"
		PropagatePhase.Outcome.WON:
			outcome_title.text = "Revolution!"
			outcome_body.text = "Anger boiled over, and the people knew exactly who to blame."
			card_title = "REVOLUTION"
			card_subtitle = "The city rose, and knew who to blame"
			Sfx.play("ending_revolution")
		PropagatePhase.Outcome.CRUSHED:
			outcome_title.text = "Crushed"
			outcome_body.text = ("Anger boiled over, but without class consciousness the riots had "
					+ "no direction and were put down.\nThe people were angry, but they did not yet know who to blame.")
			card_title = "CRUSHED"
			card_subtitle = "The riots had no direction"
			Sfx.play("ending_crushed")
		PropagatePhase.Outcome.FOUND_OUT:
			outcome_title.text = "Found out"
			outcome_body.text = "Your stealth ran out. The government traced the posters back to you."
			card_title = "FOUND OUT"
			card_subtitle = "The posters were traced back to you"
			Sfx.play("ending_found_out")
		PropagatePhase.Outcome.ARRESTED:
			outcome_title.text = "Arrested"
			outcome_body.text = ("A police patrol stopped you at %s. With your low stealth, they had "
					+ "seen enough to take you in.") % run.current_location().name
			card_title = "ARRESTED"
			card_subtitle = "Taken in at %s" % run.current_location().name
			Sfx.play("ending_arrested")
		PropagatePhase.Outcome.MARTYRED:
			var caught := ("A police patrol took you in at %s." % run.current_location().name
					if phase.last_check.get("arrested", false)
					else "Your stealth ran out and the government traced the posters back to you.")
			outcome_title.text = "Martyred"
			outcome_body.text = ("%s\nBut the city had already risen, and now it marched with your "
					+ "name on its lips.") % caught
			card_title = "MARTYRED"
			card_subtitle = "They took you, but the city rose in your name"
			Sfx.play("ending_martyred")
		PropagatePhase.Outcome.FIZZLED:
			outcome_title.text = "Fizzled"
			outcome_body.text = "%d rounds passed and the anger never boiled over." % Balance.ROUNDS
			card_title = "FIZZLED"
			card_subtitle = "The anger never boiled over"
			Sfx.play("ending_fizzled")
	if card_title.is_empty():
		outcome_panel.show()
	else:
		Game.wipe.interlude(card_title, card_subtitle, outcome_panel.show, END_TITLE_TIME)


func _on_outcome_button_pressed() -> void:
	if phase.outcome == PropagatePhase.Outcome.PHASE_COMPLETE:
		Game.finish_propagate_phase()
	else:
		Game.to_main_menu()
