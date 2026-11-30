class_name PosterDialog
extends ModalDialog

signal confirmed(poster: Poster)

const CARD_SIZE := Vector2(220, 200)
const ART_HEIGHT := 92.0
const MAX_COLUMNS := 4
const SCREEN_ROOM := 250.0

@onready var title_label: Label = %PosterDialogTitle
@onready var hint_label: Label = %PosterDialogHint
@onready var scroll: ScrollContainer = %PosterScroll
@onready var cards_box: GridContainer = %PosterCards
@onready var cancel_button: Button = %PosterCancelButton
@onready var confirm_button: Button = %PosterConfirmButton

var _selected: Poster


func _ready() -> void:
	super()
	cancel_button.pressed.connect(close)
	confirm_button.pressed.connect(_on_confirm_pressed)
	cards_box.minimum_size_changed.connect(_fit_scroll)
	hint_label.text = ("Costs %d AP and some stealth now (more where surveillance is high). It then works\n"
			+ "every END TURN while it stays up; connected locations get %d%% of its effect.\n"
			+ "Up to %d posters per location: a new one replaces the oldest.") % [
			Balance.AP_COST["post"], roundi(Balance.POST_NEIGHBOR_FACTOR * 100.0), Balance.POSTER_SLOTS]


func open(phase: PropagatePhase) -> void:
	var run := phase.run
	title_label.text = "Put up a poster at %s" % run.current_location().name
	for card in cards_box.get_children():
		cards_box.remove_child(card)
		card.queue_free()

	var kinds: Array[Poster] = []
	var counts := {}
	var name_order := {}
	for poster in run.posters:
		var key := poster.key()
		if not counts.has(key):
			kinds.append(poster)
			counts[key] = 0
		counts[key] += 1
		if not name_order.has(poster.name):
			name_order[poster.name] = name_order.size()
	kinds.sort_custom(func(a: Poster, b: Poster) -> bool:
		if a.name != b.name:
			return name_order[a.name] < name_order[b.name]
		return a.perks.size() < b.perks.size())

	_selected = null
	var group := ButtonGroup.new()
	cards_box.columns = clampi(kinds.size(), 1, MAX_COLUMNS)
	for poster in kinds:
		var card := _make_card(poster, counts[poster.key()], phase.plan_post(poster), phase.can_post(poster), run.city)
		card.button_group = group
		cards_box.add_child(card)

	confirm_button.disabled = true
	show()
	_fit_scroll()


func _fit_scroll() -> void:
	var room := maxf(get_viewport_rect().size.y - SCREEN_ROOM, CARD_SIZE.y)
	scroll.custom_minimum_size.y = minf(cards_box.get_combined_minimum_size().y, room)


func _on_confirm_pressed() -> void:
	if _selected == null:
		return
	var poster := _selected
	close()
	confirmed.emit(poster)


func _select(poster: Poster) -> void:
	_selected = poster
	confirm_button.disabled = false


func _make_card(poster: Poster, count: int, plan: ActionPlan, usable: bool, city: CityGraph) -> Button:
	var card := ChoiceCard.new(CARD_SIZE, poster.name, "%d left" % count, usable)
	if not poster.message_id.is_empty():
		card.set_art(PosterSprite.new(poster.message_id, ART_HEIGHT))
	card.toggled.connect(func(on: bool) -> void:
		if on:
			_select(poster))

	var up := plan.poster_up
	var here: Vector2 = up.turn_effects(city)[plan.location.id]
	var lines := PackedStringArray([
		"[color=%s]Here, every turn for %d turns:[/color]" % [Palette.hex(Palette.TEXT_DIM), up.turns_left],
		ChoiceCard.line("Consciousness", "%+.1f" % here.x, Palette.CONSCIOUSNESS),
		ChoiceCard.line("Anger", "%+.1f" % here.y, Palette.ANGER),
		ChoiceCard.line("Surveillance", "%+.1f" % up.surveillance, Palette.SURVEILLANCE),
		"[color=%s]Now:[/color]" % Palette.hex(Palette.TEXT_DIM),
		ChoiceCard.line("Stealth", "%+.1f" % plan.stealth_change, Palette.STEALTH),
	])
	if plan.ap_cost != Balance.AP_COST["post"]:
		lines.append(ChoiceCard.line("AP", str(plan.ap_cost), Palette.TEXT))
	card.add_text("\n".join(lines), 14)
	for warning in plan.warnings:
		card.add_text("[color=%s]%s[/color]" % [Palette.hex(Palette.ROSE), warning], 12)
	for note in plan.notes:
		card.add_text(note, 12, true)

	for perk_id in poster.perks:
		var perk := Perks.get_perk(perk_id)
		card.add_text("[b][color=%s]%s[/color][/b]  %s" % [
				Palette.hex(Palette.GOAL), perk.title, perk.description], 12)

	card.add_text(poster.description, 12, true)
	return card
