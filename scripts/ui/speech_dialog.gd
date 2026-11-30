class_name SpeechDialog
extends ModalDialog

signal confirmed(tone: String)

const CARD_SIZE := Vector2(250, 180)

@onready var title_label: Label = %SpeechDialogTitle
@onready var hint_label: Label = %SpeechDialogHint
@onready var cards_box: HBoxContainer = %SpeechCards
@onready var cancel_button: Button = %SpeechCancelButton
@onready var confirm_button: Button = %SpeechConfirmButton

var _selected := ""


func _ready() -> void:
	super()
	cancel_button.pressed.connect(close)
	confirm_button.pressed.connect(_on_confirm_pressed)


func open(phase: PropagatePhase) -> void:
	var loc := phase.run.current_location()
	title_label.text = "Give a speech at %s" % loc.name
	for card in cards_box.get_children():
		cards_box.remove_child(card)
		card.queue_free()

	_selected = ""
	var group := ButtonGroup.new()
	var notes := PackedStringArray()
	for tone_id: String in Balance.SPEECH_TONES:
		var tone: Dictionary = Balance.SPEECH_TONES[tone_id]
		var plan := phase.plan_speech(tone_id)
		notes = plan.warnings + plan.notes
		var card := ChoiceCard.new(CARD_SIZE, tone["name"],
				"%d%% chance to be spotted (dice: %s)" % [roundi(plan.risk_chance * 100.0),
						Dice.rule_at_most(plan.risk_chance)], phase.can_speech(tone_id))
		card.button_group = group
		card.toggled.connect(func(on: bool) -> void:
			if on:
				_select(tone_id))
		var here: Vector2 = plan.effects.get(loc.id, Vector2.ZERO)
		card.add_text("\n".join(PackedStringArray([
			ChoiceCard.line("Consciousness", "%+d" % roundi(here.x), Palette.CONSCIOUSNESS),
			ChoiceCard.line("Anger", "%+d" % roundi(here.y), Palette.ANGER),
			ChoiceCard.line("If spotted:  Stealth", "%+d" % roundi(plan.risk_stealth_change), Palette.STEALTH),
		])), 14)
		card.add_text(tone["description"], 12, true)
		cards_box.add_child(card)

	var hint := PackedStringArray([
		"Costs %d AP. Connected locations get %d%% of the effect." % [
				Balance.AP_COST["speech"], roundi(Balance.SPEECH_NEIGHBOR_FACTOR * 100.0)],
		"The effect is certain; being spotted is the gamble.",
	])
	hint.append_array(notes)
	hint_label.text = "\n".join(hint)
	confirm_button.disabled = true
	show()


func _on_confirm_pressed() -> void:
	if _selected.is_empty():
		return
	var tone := _selected
	close()
	confirmed.emit(tone)


func _select(tone: String) -> void:
	_selected = tone
	confirm_button.disabled = false
