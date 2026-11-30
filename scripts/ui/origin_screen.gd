class_name OriginScreen
extends Control

const CARD_SIZE := Vector2(240, 220)
const ICON_SCALE := 2.0
const ICON_MARGIN := Vector2(26, 26)

@onready var cards_box: HBoxContainer = %Cards
@onready var back_button: Button = %BackButton
@onready var begin_button: Button = %BeginButton

var _picked := ""


func _ready() -> void:
	var group := ButtonGroup.new()
	for origin_id: String in Balance.ORIGINS:
		var card := _make_card(origin_id)
		card.button_group = group
		card.toggled.connect(func(on: bool) -> void:
			if on:
				_pick(origin_id))
		cards_box.add_child(card)
	begin_button.disabled = true
	begin_button.pressed.connect(_begin)
	back_button.pressed.connect(Game.to_main_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		Game.to_main_menu()


func _pick(origin_id: String) -> void:
	_picked = origin_id
	begin_button.disabled = false
	begin_button.text = "BEGIN AS %s" % Balance.ORIGINS[origin_id]["name"].to_upper()


func _begin() -> void:
	if _picked != "":
		Game.begin_run(_picked)


func _make_card(origin_id: String) -> ChoiceCard:
	var origin: Dictionary = Balance.ORIGINS[origin_id]
	var district: Dictionary = Balance.DISTRICT_TYPES[origin["district"]]
	var card := ChoiceCard.new(CARD_SIZE, origin["name"], "Starts in: %s" % district["name"], true)
	card.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var posters := Balance.origin_poster_count(origin_id)
	var perks := mini(origin["perks"], posters)
	card.add_text("\n".join(PackedStringArray([
		ChoiceCard.line("Stealth cost", "×%s" % _multiplier(Balance.origin_stealth_cost(origin_id)), Palette.STEALTH),
		ChoiceCard.line("Money", "%s Nuxt" % PrepareScreen.thousands(origin["money"]), Palette.TEXT_DIM),
		ChoiceCard.line("Posters", "%d  (%d with an idea)" % [posters, perks], Palette.TEXT_DIM),
	])), 14)
	card.add_text(_stealth_hint(origin["stealth"]), 12, true)
	card.add_text(origin["description"], 13, true)
	card.add_child(_district_icon(origin["district"]))
	return card


static func _stealth_hint(stealth: float) -> String:
	if stealth > 1.0:
		return "Loses stealth %s× slower than most." % _multiplier(stealth)
	if stealth < 1.0:
		return "Loses stealth %s× faster than most." % _multiplier(1.0 / stealth)
	return "Loses stealth at the normal rate."


static func _multiplier(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")


func _district_icon(district_type: String) -> Control:
	var icon := Control.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.anchor_left = 1.0
	icon.anchor_right = 1.0
	icon.offset_left = -ICON_MARGIN.x
	icon.offset_right = -ICON_MARGIN.x
	icon.offset_top = ICON_MARGIN.y
	icon.offset_bottom = ICON_MARGIN.y
	icon.draw.connect(func() -> void:
		for shape: Array in MapView.DISTRICT_ICONS[district_type]:
			var points := PackedVector2Array()
			for point: Vector2 in shape:
				points.append(point * ICON_SCALE)
			icon.draw_colored_polygon(points, Color(Palette.DARK, 0.75)))
	return icon
