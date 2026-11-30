class_name PrepareScreen
extends Control

enum Step { BRIEFING, IDEAS, DESIGN }
const STEP_NAMES := ["1 · Briefing", "2 · Ideas & Means", "3 · Design & Print"]

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var money_label: Label = %MoneyLabel
@onready var info_label: Label = %InfoLabel
@onready var people_label: Label = %PeopleLabel
@onready var labour_label: Label = %LabourLabel

@onready var message_cards: VBoxContainer = %MessageCards
@onready var consciousness_slider: HSlider = %ConsciousnessSlider
@onready var consciousness_value: Label = %ConsciousnessValue
@onready var anger_slider: HSlider = %AngerSlider
@onready var anger_value: Label = %AngerValue
@onready var format_buttons: HBoxContainer = %FormatButtons
@onready var perk_buttons: HFlowContainer = %PerkButtons
@onready var design_preview: RichTextLabel = %DesignPreview
@onready var poster_preview: PosterSprite = %PosterPreview
@onready var glue_buttons: HFlowContainer = %GlueButtons
@onready var copies_minus: Button = %CopiesMinus
@onready var copies_label: Label = %CopiesLabel
@onready var copies_plus: Button = %CopiesPlus
@onready var copies_max: Button = %CopiesMax
@onready var cost_label: RichTextLabel = %CostLabel
@onready var print_button: Button = %PrintButton

@onready var pull_button: Button = %PullButton
@onready var ideas_hint: RichTextLabel = %IdeasHint
@onready var stash_list: RichTextLabel = %StashList
@onready var means_text: RichTextLabel = %MeansText
@onready var upgrade_button: Button = %UpgradeButton
@onready var inventory_title: Label = %InventoryTitle
@onready var inventory_list: RichTextLabel = %InventoryList

@onready var step_bar: HBoxContainer = %StepBar
@onready var briefing_page: Control = %BriefingPage
@onready var ideas_page: Control = %IdeasPage
@onready var design_page: Control = %DesignPage
@onready var report_heading: Label = %ReportHeading
@onready var report_text: RichTextLabel = %ReportText
@onready var event_panel: PrepareEventPanel = %EventPanel

@onready var log_label: RichTextLabel = %Log
@onready var next_button: Button = %NextButton
@onready var result_dialog: EventDialog = %ResultDialog
@onready var confirm_dialog: ConfirmDialog = %ConfirmDialog

const MESSAGE_CARD_SIZE := Vector2(0, 80)
const MESSAGE_ART_HEIGHT := 72.0
const LOG_LINES := 2

var phase: PreparePhase
var design := PosterDesign.new()
var copies := 1
var step := Step.BRIEFING
var _step_buttons: Array[Button] = []
var _log_lines: Array[String] = []
var _messages_built := ""
var _perks_built := ""
var _updating := false
var tutorial: PrepareTutorial


func _ready() -> void:
	phase = PreparePhase.new(Game.run)
	phase.changed.connect(_refresh)
	phase.message.connect(_log)

	consciousness_slider.value_changed.connect(_on_slider_changed)
	anger_slider.value_changed.connect(_on_slider_changed)
	copies_minus.pressed.connect(func() -> void: _set_copies(copies - 1))
	copies_plus.pressed.connect(func() -> void: _set_copies(copies + 1))
	copies_max.pressed.connect(func() -> void: _set_copies(phase.max_copies(design)))
	print_button.pressed.connect(_on_print_pressed)
	pull_button.pressed.connect(_on_pull_pressed)
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	next_button.pressed.connect(_on_next_pressed)
	event_panel.chosen.connect(phase.choose)

	_build_step_bar()
	_build_choice_row(format_buttons, Balance.FORMATS, design.format_id,
			func(id: String) -> String: return _format_label(id),
			func(id: String) -> void: design.format_id = id)
	_build_choice_row(glue_buttons, Balance.GLUES, design.glue_id,
			func(id: String) -> String: return _glue_label(id),
			func(id: String) -> void: design.glue_id = id)
	ideas_hint.text = _ideas_hint()

	design.set_message(_first_unlocked_message())
	_log("[b]Round %d is over.[/b] Turn what you gathered into posters." % Game.run.round_number)
	phase.begin()
	event_panel.open(phase)
	_show_step(Step.BRIEFING)
	if Game.run.tutorial:
		tutorial = PrepareTutorial.new(self)
		add_child(tutorial)


func _build_step_bar() -> void:
	var group := ButtonGroup.new()
	for i in STEP_NAMES.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.text = STEP_NAMES[i]
		button.custom_minimum_size = Vector2(170, 32)
		button.toggled.connect(func(on: bool) -> void:
			if on and not _updating:
				_show_step(i))
		step_bar.add_child(button)
		_step_buttons.append(button)


func _show_step(which: Step) -> void:
	step = which
	briefing_page.visible = which == Step.BRIEFING
	ideas_page.visible = which == Step.IDEAS
	design_page.visible = which == Step.DESIGN
	_refresh()


func _step_open(which: Step) -> bool:
	return which == Step.BRIEFING or not phase.event_pending()


func _refresh_steps() -> void:
	for i in _step_buttons.size():
		var button := _step_buttons[i]
		button.set_pressed_no_signal(i == step)
		button.disabled = not _step_open(i)
		button.tooltip_text = "" if _step_open(i) else "Make the decision on the briefing first."
	if step == Step.DESIGN:
		next_button.text = "Continue to round %d" % (Game.run.round_number + 1) if tutorial == null \
				else "Finish the tutorial"
		next_button.disabled = false
	else:
		next_button.text = "Next: %s" % STEP_NAMES[step + 1].get_slice(" · ", 1)
		next_button.disabled = not _step_open(step + 1)
		next_button.tooltip_text = "" if not next_button.disabled else "Make the decision first."


func _first_unlocked_message() -> String:
	for id: String in Balance.MESSAGES:
		if Game.run.message_unlocked(id):
			return id
	return ""


func _build_choice_row(row: Container, options: Dictionary, selected: String,
		label_of: Callable, on_pick: Callable) -> void:
	var group := ButtonGroup.new()
	for id: String in options:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.text = label_of.call(id)
		button.set_meta("id", id)
		button.button_pressed = id == selected
		button.toggled.connect(func(on: bool) -> void:
			if on and not _updating:
				on_pick.call(id)
				_refresh())
		row.add_child(button)


func _refresh() -> void:
	_updating = true
	var run := Game.run
	var cond := run.condition()
	title_label.text = "Prepare · before round %d of %d" % [run.round_number + 1, Balance.ROUNDS]
	if cond["price_mult"] == 1.0:
		subtitle_label.text = "%s · normal prices" % cond["name"]
	else:
		subtitle_label.text = "%s · prices ×%s" % [cond["name"], _number(cond["price_mult"])]
	money_label.text = "Money  %s Nuxt" % thousands(run.money)
	info_label.text = "Info  %d" % run.info
	people_label.text = "People  %d" % run.people
	if phase.reserved_members > 0:
		people_label.text += " (%d on event work)" % phase.reserved_members
	labour_label.text = "Labour  %d / %d copies" % [phase.labour_left(), phase.labour_capacity()]

	_refresh_messages()
	_sync_toggles(message_cards, design.message_id)
	_sync_toggles(format_buttons, design.format_id)
	_sync_toggles(glue_buttons, design.glue_id)
	_refresh_sliders()
	_refresh_perk_buttons()
	_refresh_preview()
	_refresh_print()
	_refresh_stash()
	_refresh_means()
	_refresh_inventory()
	_refresh_report()
	_refresh_steps()
	_updating = false


func _refresh_report() -> void:
	var run := Game.run
	var report := run.last_propagate_report
	var cond := run.condition()
	report_heading.text = "ROUND %d REPORT" % run.round_number
	var up := 0
	for modifier in run.modifiers:
		if modifier is PosterUp:
			up += 1
	var lines := PackedStringArray([
		"Money earned   [b]+%s Nuxt[/b]" % thousands(report.get("money", 0)),
		"Info gathered   [b]+%d[/b]" % report.get("info", 0),
		"People recruited   [b]+%d[/b]" % report.get("recruits", 0),
		"Members arrested   [b]%d[/b]" % report.get("members_lost", 0),
		"Posters put up   [b]%d[/b]" % report.get("posts", 0),
		"Speeches given   [b]%d[/b]" % report.get("speeches", 0),
		"",
		"Posters still up on the map   [b]%d[/b]" % up,
		"Posters in hand   [b]%d[/b]" % run.posters.size(),
		"",
		"[b]%s[/b]" % cond["name"],
		_dim(cond["description"]),
	])
	if cond["price_mult"] != 1.0:
		lines.append(_dim("Workshop prices ×%s." % _number(cond["price_mult"])))
	lines.append("")
	lines.append(_dim("+%d stealth when the next round starts." % roundi(Balance.STEALTH_RECOVERY_BETWEEN_ROUNDS)))
	report_text.text = "\n".join(lines)


func _sync_toggles(row: Control, id: String) -> void:
	for button in row.get_children():
		if button is BaseButton and button.has_meta("id"):
			button.set_pressed_no_signal(button.get_meta("id") == id)


func _refresh_messages() -> void:
	var run := Game.run
	var ids: Array[String] = []
	for id: String in Balance.MESSAGES:
		if run.message_unlocked(id):
			ids.append(id)
	var built := ",".join(PackedStringArray(ids))
	if built == _messages_built:
		return
	_messages_built = built
	for card in message_cards.get_children():
		message_cards.remove_child(card)
		card.queue_free()
	for id: String in Balance.MESSAGES:
		if not ids.has(id):
			ids.append(id)

	var group := ButtonGroup.new()
	for id in ids:
		var message: Dictionary = Balance.MESSAGES[id]
		var unlocked := run.message_unlocked(id)
		var card := ChoiceCard.new(MESSAGE_CARD_SIZE, message["headline"],
				message["kind"] if unlocked else "Locked: an event choice unlocks it",
				unlocked, "An event choice unlocks this message.")
		card.button_group = group
		card.set_meta("id", id)
		card.button_pressed = id == design.message_id
		card.set_art(PosterSprite.new(id, MESSAGE_ART_HEIGHT))
		card.add_text(_stats_text(Vector3(message["consciousness"], message["anger"], message["visibility"]), true), 13)
		card.toggled.connect(func(on: bool) -> void:
			if on and not _updating:
				design.set_message(id)
				_refresh.call_deferred())
		message_cards.add_child(card)


func _refresh_sliders() -> void:
	var message := design.message()
	var base_c: float = message["consciousness"]
	var base_a: float = message["anger"]
	consciousness_slider.min_value = maxf(base_c - Balance.SLIDER_RANGE, 0.0)
	consciousness_slider.max_value = base_c + Balance.SLIDER_RANGE
	consciousness_slider.value = base_c + design.adjust_consciousness
	anger_slider.min_value = base_a - Balance.SLIDER_RANGE
	anger_slider.max_value = base_a + Balance.SLIDER_RANGE
	anger_slider.value = base_a + design.adjust_anger
	consciousness_value.text = _slider_text(base_c + design.adjust_consciousness, design.adjust_consciousness, false)
	anger_value.text = _slider_text(base_a + design.adjust_anger, design.adjust_anger, true)


func _refresh_perk_buttons() -> void:
	var stash := Game.run.perk_stash
	if not design.perk_id.is_empty() and not stash.has(design.perk_id):
		design.perk_id = ""
	var sorted := PackedStringArray(stash)
	sorted.sort()
	var built := ",".join(sorted) + "|" + design.perk_id
	if built == _perks_built:
		return
	_perks_built = built
	for child in perk_buttons.get_children():
		perk_buttons.remove_child(child)
		child.queue_free()

	var group := ButtonGroup.new()
	_add_perk_button(group, "", "None", "")
	for id in _distinct(stash):
		var perk := Perks.get_perk(id)
		var count := stash.count(id)
		var label: String = perk.title if count == 1 else "%s ×%d" % [perk.title, count]
		_add_perk_button(group, id, label, "%s. %s" % [perk.tier.capitalize(), perk.description])
	if stash.is_empty():
		var hint := Label.new()
		hint.text = "No ideas yet: develop them in 2 · Ideas & Means."
		hint.modulate = Color(1, 1, 1, 0.6)
		hint.add_theme_font_size_override("font_size", 13)
		perk_buttons.add_child(hint)


func _add_perk_button(group: ButtonGroup, perk_id: String, label: String, tip: String) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.text = label
	button.tooltip_text = tip
	button.button_pressed = perk_id == design.perk_id
	button.toggled.connect(func(on: bool) -> void:
		if on and not _updating:
			design.perk_id = perk_id
			_refresh.call_deferred())
	perk_buttons.add_child(button)


func _refresh_preview() -> void:
	poster_preview.message_id = design.message_id
	var target := design.target()
	var means := Game.run.means()
	var deviation: float = means["deviation"]
	var rows := [
		["", _dim("Per copy"), _dim("Printed")],
		[_colored("Consciousness", Palette.CONSCIOUSNESS), "%d" % roundi(target.x), "%d to %d" % [
				roundi(maxf(roundf(target.x - deviation), 0.0)), roundi(target.x + deviation)]],
		[_colored("Anger", Palette.ANGER), "%+d" % roundi(target.y), "%+d to %+d" % [
				roundi(target.y - deviation), roundi(target.y + deviation)]],
		[_colored("Visibility", Palette.SURVEILLANCE), "%d" % roundi(target.z), "%d" % roundi(target.z)],
	]
	var table := "[table=3]"
	for row: Array in rows:
		for cell: String in row:
			table += "[cell padding=0,1,10,1]%s[/cell]" % cell
	table += "[/table]"
	var lines := PackedStringArray([table])
	lines.append(_dim("%s ±%s: one roll for the whole print run." % [means["name"], _number(deviation)]))
	lines.append(_dim("Once posted it stays up %d turns and adds %d%% of these every END TURN." % [
			design.turns(), roundi(Balance.POSTER_TURN_FACTOR * 100.0)]))
	design_preview.text = "\n".join(lines)


func _refresh_print() -> void:
	var run := Game.run
	var most := phase.max_copies(design)
	copies = clampi(copies, 1, maxi(most, 1))
	copies_label.text = str(copies)
	copies_minus.disabled = copies <= 1
	copies_plus.disabled = copies >= most
	copies_max.disabled = copies >= most

	var cond := run.condition()
	var lines := PackedStringArray()
	var price_note: String = "" if cond["price_mult"] == 1.0 else ", prices ×%s" % _number(cond["price_mult"])
	lines.append("Cost [b]%s Nuxt[/b]   %s" % [thousands(phase.print_cost(design, copies)),
			_dim("(%s per copy%s)" % [thousands(phase.print_cost(design, 1)), price_note])])
	var working := maxi(run.people - phase.reserved_members, 0)
	lines.append("Labour  %d of %d copies left   %s" % [phase.labour_left(), phase.labour_capacity(),
			_dim("(%d member%s × %d)" % [working, "" if working == 1 else "s", run.means()["copies"]])])
	var problem := phase.print_problem(design, copies)
	if not problem.is_empty():
		lines.append(_colored(problem, Palette.ANGER))
	cost_label.text = "\n".join(lines)
	print_button.disabled = not problem.is_empty()
	print_button.text = "Print %d cop%s" % [copies, "y" if copies == 1 else "ies"]


func _refresh_stash() -> void:
	var stash := Game.run.perk_stash
	pull_button.text = "Develop · %d info" % Balance.GACHA_COST
	var problem := phase.pull_problem()
	pull_button.disabled = not problem.is_empty()
	pull_button.tooltip_text = problem
	if stash.is_empty():
		stash_list.text = _dim("You have no ideas yet.")
		return
	var lines := PackedStringArray(["[b]Your ideas[/b]"])
	for id in _distinct(stash):
		var perk := Perks.get_perk(id)
		var count := stash.count(id)
		lines.append("%s  [b]%s[/b]%s\n%s" % [_tier_tag(perk.tier), perk.title,
				"" if count == 1 else "  ×%d" % count, _dim(perk.description)])
	stash_list.text = "\n".join(lines)


func _refresh_means() -> void:
	var run := Game.run
	var lines := PackedStringArray([
		_dim("Better means print more copies per member, and the print roll lands closer "
				+ "to the design. An upgrade lasts the whole run."),
		"",
	])
	for level in Balance.MEANS.size():
		var means: Dictionary = Balance.MEANS[level]
		var line: String = "%s   ±%s roll · %d copies per member" % [
				means["name"], _number(means["deviation"]), means["copies"]]
		if level == run.means_level:
			lines.append("[b]%s   (yours)[/b]" % line)
		elif level == run.means_level + 1:
			lines.append("%s · %s Nuxt" % [line, thousands(Balance.means_price(level, run.condition()))])
		elif level < run.means_level:
			lines.append(_dim(line))
		else:
			lines.append(_dim("%s · %s Nuxt" % [line, thousands(Balance.means_price(level, run.condition()))]))
	if phase.has_next_means():
		var next: Dictionary = Balance.MEANS[run.means_level + 1]
		upgrade_button.text = "Upgrade to %s · %s Nuxt" % [next["name"], thousands(phase.next_means_price())]
	else:
		upgrade_button.text = "Best means already"
	var problem := phase.upgrade_problem()
	upgrade_button.disabled = not problem.is_empty()
	upgrade_button.tooltip_text = problem
	means_text.text = "\n".join(lines)


func _refresh_inventory() -> void:
	var run := Game.run
	inventory_title.text = "POSTERS IN HAND (%d)" % run.posters.size()
	var kinds: Array[Poster] = []
	var counts := {}
	for poster in run.posters:
		var key := poster.key()
		if not counts.has(key):
			kinds.append(poster)
			counts[key] = 0
		counts[key] += 1
	kinds.reverse()
	var lines := PackedStringArray()
	for poster in kinds:
		var line: String = "[b]%d×[/b] %s" % [counts[poster.key()], poster.name]
		if not poster.format_id.is_empty():
			line += _dim(" · " + Balance.FORMATS[poster.format_id]["name"])
		line += "\n      " + _stats_text(Vector3(poster.consciousness, poster.anger, poster.visibility), true)
		for perk_id in poster.perks:
			var perk := Perks.get_perk(perk_id)
			line += "  " + _colored(perk.title, _tier_color(perk.tier))
		lines.append(line)
	inventory_list.text = "\n".join(lines) if not lines.is_empty() else _dim("None.")


func _log(text: String) -> void:
	_log_lines.append(text)
	while _log_lines.size() > LOG_LINES:
		_log_lines.pop_front()
	log_label.text = "\n".join(_log_lines)


func _on_slider_changed(_value: float) -> void:
	if _updating:
		return
	var message := design.message()
	design.adjust_consciousness = consciousness_slider.value - message["consciousness"]
	design.adjust_anger = anger_slider.value - message["anger"]
	_refresh()


func _set_copies(value: int) -> void:
	copies = value
	_refresh()


func _on_print_pressed() -> void:
	if not phase.print_problem(design, copies).is_empty():
		return
	var headline: String = design.message()["headline"]
	var target := design.target()
	var means := Game.run.means()
	var count := copies
	var cost := phase.print_cost(design, copies)
	var perk_id := design.perk_id
	var details: String = "%s · %s · stays up %d turns once posted" % [
			Balance.FORMATS[design.format_id]["name"], Balance.GLUES[design.glue_id]["name"], design.turns()]
	var stats := phase.print_run(design, copies)

	var lines := PackedStringArray([
		"Every copy got:",
		_stats_text(stats, false),
		_dim("Target was %s. %s rolls ±%s." % [_stats_text(target, true), means["name"], _number(means["deviation"])]),
		"",
		details,
	])
	if not perk_id.is_empty():
		lines.append("Idea on every copy: [b]%s[/b]" % Perks.get_perk(perk_id).title)
	lines.append(_dim("Cost %s Nuxt · %d copies of labour" % [thousands(cost), count]))
	result_dialog.announce_text("PRINTED", "%d × %s" % [count, headline], "\n".join(lines))


func _on_pull_pressed() -> void:
	if not phase.pull_problem().is_empty():
		return
	var perk := Perks.get_perk(phase.pull_perk())
	result_dialog.announce_text("NEW IDEA · %s" % perk.tier.to_upper(), perk.title, "%s\n\n%s" % [
			perk.description,
			_dim("Saved with your ideas. Put it on a design in 3 · Design & Print: every copy of that print run gets it.")])


func _on_upgrade_pressed() -> void:
	if not phase.upgrade_problem().is_empty():
		return
	var now := Game.run.means()
	var next: Dictionary = Balance.MEANS[Game.run.means_level + 1]
	confirm_dialog.ask("Upgrade to %s?" % next["name"],
			("Costs [b]%s Nuxt[/b] and lasts the whole run.\n"
			+ "Print roll ±%s (now ±%s) · %d copies per member (now %d).") % [
			thousands(phase.next_means_price()), _number(next["deviation"]), _number(now["deviation"]),
			next["copies"], now["copies"]],
			"Upgrade", phase.upgrade_means)


func _on_next_pressed() -> void:
	if step != Step.DESIGN:
		if _step_open(step + 1):
			_show_step(step + 1)
		return
	var leave := Game.finish_prepare_phase if tutorial == null else tutorial.finish
	var labour := phase.labour_left()
	var could_print := ("Your members could still print %d more cop%s this phase. "
			+ "Unused labour doesn't carry over.") % [labour, "y" if labour == 1 else "ies"]
	if phase.copies_printed == 0:
		var why := phase.print_blocker()
		var body := ("You haven't printed anything this phase. " + could_print) if why.is_empty() \
				else "You can't print anything this phase: %s." % why
		confirm_dialog.ask("Leave without printing?", body + "\n\n" + _posters_in_hand_text(),
				"Continue", leave)
	elif phase.can_print_more():
		confirm_dialog.ask("Leave the workshop?", could_print, "Continue", leave)
	else:
		leave.call()


func _posters_in_hand_text() -> String:
	var next_round := Game.run.round_number + 1
	var in_hand := Game.run.posters.size()
	if in_hand == 0:
		return _colored("You go into round %d with no posters at all." % next_round, Palette.ROSE)
	return "You go into round %d with %d poster%s in hand." % [next_round, in_hand, "" if in_hand == 1 else "s"]


static func _format_label(id: String) -> String:
	var format: Dictionary = Balance.FORMATS[id]
	return "%s ×%s" % [format["name"], _number(format["mult"])]


static func _glue_label(id: String) -> String:
	var glue: Dictionary = Balance.GLUES[id]
	if glue["turns"] == 0:
		return glue["name"]
	return "%s  +%d turns" % [glue["name"], glue["turns"]]


static func _stats_text(stats: Vector3, short: bool) -> String:
	var names := ["C", "A", "V"] if short else ["Consciousness", "Anger", "Visibility"]
	return "%s %d · %s %+d · %s %d" % [
			_colored(names[0], Palette.CONSCIOUSNESS), roundi(stats.x),
			_colored(names[1], Palette.ANGER), roundi(stats.y),
			_colored(names[2], Palette.SURVEILLANCE), roundi(stats.z)]


static func _slider_text(value: float, adjust: float, signed: bool) -> String:
	var shown: String = ("%+d" if signed else "%d") % roundi(value)
	if is_zero_approx(adjust):
		return "%s (base)" % shown
	return "%s (%+d)" % [shown, roundi(adjust)]


static func _tier_color(tier: String) -> Color:
	match tier:
		"lasting":
			return Palette.ROSE
		"tactic":
			return Palette.BROWN
	return Palette.DUST


static func _tier_tag(tier: String) -> String:
	return "[b]%s[/b]" % _colored(tier.to_upper(), _tier_color(tier))


static func _ideas_hint() -> String:
	var total := 0.0
	for tier: String in Balance.PERK_TIER_WEIGHTS:
		total += Balance.PERK_TIER_WEIGHTS[tier]
	var does := {
		"design": "only changes the design's stats",
		"tactic": "acts once, when the poster goes up",
		"lasting": "keeps working while the poster is up",
	}
	var lines := PackedStringArray([
		"Talking to people gives info. Developing costs %d info and gives one idea at random:" % Balance.GACHA_COST,
	])
	for tier: String in Balance.PERK_TIER_WEIGHTS:
		lines.append("%s  %d%%   %s" % [_tier_tag(tier),
				roundi(Balance.PERK_TIER_WEIGHTS[tier] / total * 100.0), does.get(tier, "")])
	lines.append(_dim("Put an idea on a design in step 3. Every copy of that print run gets it, and the idea is used up."))
	return "\n".join(lines)


static func _distinct(ids: Array[String]) -> Array[String]:
	var found: Array[String] = []
	for id in ids:
		if not found.has(id):
			found.append(id)
	return found


static func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [Palette.hex(color), text]


static func _dim(text: String) -> String:
	return _colored(text, Palette.TEXT_DIM)


static func _number(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")


static func thousands(value: int) -> String:
	var digits := str(absi(value))
	var grouped := ""
	while digits.length() > 3:
		grouped = "," + digits.substr(digits.length() - 3) + grouped
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + digits + grouped
