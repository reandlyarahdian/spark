class_name PrepareEventPanel
extends VBoxContainer

signal chosen(index: int)

const CARD_SIZE := Vector2(220, 200)

@onready var kicker_label: Label = %ChoiceKicker
@onready var title_label: Label = %ChoiceTitle
@onready var body_label: RichTextLabel = %ChoiceBody
@onready var cards_box: HBoxContainer = %ChoiceCards
@onready var confirm_button: Button = %ChoiceConfirmButton
@onready var outcome_label: RichTextLabel = %ChoiceOutcome

var _event := {}
var _selected := -1


func _ready() -> void:
	confirm_button.pressed.connect(_on_confirm_pressed)


func open(phase: PreparePhase) -> void:
	for card in cards_box.get_children():
		cards_box.remove_child(card)
		card.queue_free()
	outcome_label.hide()
	if not phase.event_pending():
		kicker_label.text = "BRIEFING"
		title_label.text = "No new developments"
		body_label.text = "Nothing calls for a decision this time. Go on to the workshop."
		cards_box.hide()
		confirm_button.hide()
		return

	_event = phase.event()
	kicker_label.text = "DECISION · %s" % phase.event_location.name.to_upper()
	title_label.text = _event["title"]
	body_label.text = "%s\n[color=%s]Choose one. Members on event work print nothing this phase.[/color]" % [
			_event["situation"], Palette.hex(Palette.TEXT_DIM)]
	_selected = -1
	var group := ButtonGroup.new()
	var choices: Array = _event["choices"]
	for i in choices.size():
		var choice: Dictionary = choices[i]
		var problem := phase.choice_problem(i)
		var card := ChoiceCard.new(CARD_SIZE, choice["name"], _cost_text(choice), problem.is_empty(), problem)
		card.button_group = group
		card.toggled.connect(func(on: bool) -> void:
			if on:
				_selected = i
				confirm_button.disabled = false)
		card.add_text("[b]Now[/b]  " + choice["now"], 13)
		card.add_text("[b]Later[/b]  " + choice["later"], 13, true)
		if phase.choice_takes_all_labour(i):
			card.add_text("[color=%s]Takes all your labour: you won't be able to print this phase.[/color]" % [
					Palette.hex(Palette.ROSE)], 13)
		cards_box.add_child(card)
	cards_box.show()
	confirm_button.disabled = true
	confirm_button.show()


static func _cost_text(choice: Dictionary) -> String:
	var parts := PackedStringArray()
	if choice.get("money", 0) > 0:
		parts.append("%s Nuxt" % PrepareScreen.thousands(choice["money"]))
	if choice.get("info", 0) > 0:
		parts.append("%d info" % choice["info"])
	if choice.get("members", 0) > 0:
		var members: int = choice["members"]
		parts.append("1 member's labour" if members == 1 else "%d members' labour" % members)
	return "No cost" if parts.is_empty() else "Costs " + " + ".join(parts)


func _on_confirm_pressed() -> void:
	if _selected < 0:
		return
	var choice: Dictionary = _event["choices"][_selected]
	cards_box.hide()
	confirm_button.hide()
	outcome_label.text = "You chose [b]%s[/b] (%s).\n[b]Now[/b]  %s\n[b]Later[/b]  %s" % [
			choice["name"], _cost_text(choice).to_lower(), choice["now"], choice["later"]]
	outcome_label.show()
	chosen.emit(_selected)
