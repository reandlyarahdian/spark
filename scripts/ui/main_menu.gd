extends Control

const MENU_SIZE := 28
const MENU_SPACING := 3
const PASTE_TIME := 0.16
const PEEL_TIME := 0.12
const PASTE_SCALE := 1.06

const CREDITS_TEAM := [
	["Director", "Tiruda"],
	["Game design","Nonama\nGabutgamingren\nTiruda\nmyticalCat\nrondosatoru"],
	["Programming", "Gabutgamingren\nmyticalCat"],
	["Art", "Nonama\nmyticalCat"],
	["Sound design", "rondosatoru"],
]
const CREDITS_OTHER := [
	["Music", "数のない夜明け\n\"Dawn Without Numbers\"\nby modest by default, from\nA compendium of anti-democratic essays"],
	["Engine", "Godot Engine, MIT licence\ngodotengine.org/license"],
	["Font for the Japanese", "Droid Sans Fallback, Google Corp.\nApache License 2.0"],
]
const JAPANESE_FONT := preload("res://ui/fonts/droid_sans_fallback_subset.ttf")

@onready var new_game_button: Button = %NewGameButton
@onready var how_to_play_button: Button = %HowToPlayButton
@onready var credits_button: Button = %CreditsButton
@onready var quit_button: Button = %QuitButton
@onready var credits: Control = %Credits
@onready var credits_backdrop: Control = %CreditsBackdrop
@onready var credits_sheet: Control = %CreditsSheet
@onready var credits_heading: Label = %CreditsHeading
@onready var credits_team: RichTextLabel = %CreditsTeam
@onready var credits_other: RichTextLabel = %CreditsOther
@onready var back_button: Button = %BackButton

var _sheet_tween: Tween


func _ready() -> void:
	credits_heading.add_theme_font_override("font", Typeface.poster(Typeface.HEADING_WEIGHT, Typeface.NARROW, MENU_SPACING))
	for copy: ColorRect in [$Poster/Copy, $Credits/CreditsSheet/Copy]:
		var copier := copy.material as ShaderMaterial
		copier.set_shader_parameter("paper", Palette.SAND)
		copier.set_shader_parameter("ink_a", Palette.DARK)
		copier.set_shader_parameter("ink_b", Palette.ROSE)
	var menu_font := Typeface.poster(Typeface.BUTTON_WEIGHT, Typeface.NARROW, MENU_SPACING)
	for button in [new_game_button, how_to_play_button, credits_button, quit_button, back_button]:
		_print_style(button, menu_font)

	new_game_button.pressed.connect(Game.start_new_game)
	how_to_play_button.pressed.connect(Game.start_tutorial)
	credits_button.pressed.connect(_show_credits)
	quit_button.pressed.connect(get_tree().quit)
	quit_button.visible = not OS.has_feature("web")
	back_button.pressed.connect(_hide_credits)
	credits_backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_hide_credits())
	var with_japanese := FontVariation.new()
	with_japanese.base_font = get_theme_default_font()
	with_japanese.fallbacks = [JAPANESE_FONT]
	credits_other.add_theme_font_override("normal_font", with_japanese)
	credits_team.text = _credits_bbcode(CREDITS_TEAM)
	credits_other.text = _credits_bbcode(CREDITS_OTHER)
	credits.hide()


func _unhandled_input(event: InputEvent) -> void:
	if credits.visible and event.is_action_pressed("ui_cancel"):
		_hide_credits()
		accept_event()
		return
	if get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_down")
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_focus_next")):
		(back_button if credits.visible else new_game_button).grab_focus()
		accept_event()


func _show_credits() -> void:
	get_viewport().gui_release_focus()
	credits.show()
	_animate_sheet(PASTE_SCALE, 1.0, 0.0, 1.0, PASTE_TIME, Tween.EASE_OUT)


func _hide_credits() -> void:
	if not credits.visible:
		return
	get_viewport().gui_release_focus()
	_animate_sheet(1.0, 1.0, 1.0, 0.0, PEEL_TIME, Tween.EASE_IN)
	_sheet_tween.tween_callback(credits.hide)


func _animate_sheet(from_scale: float, to_scale: float, from_alpha: float, to_alpha: float,
		duration: float, ease_type: Tween.EaseType) -> void:
	if _sheet_tween != null:
		_sheet_tween.kill()
	credits_sheet.scale = Vector2.ONE * from_scale
	credits_sheet.modulate.a = from_alpha
	_sheet_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(ease_type)
	_sheet_tween.tween_property(credits_sheet, "scale", Vector2.ONE * to_scale, duration)
	_sheet_tween.tween_property(credits_sheet, "modulate:a", to_alpha, duration)
	_sheet_tween.chain()


func _credits_bbcode(entries: Array) -> String:
	var parts: PackedStringArray = []
	for entry in entries:
		parts.append("[color=%s]%s[/color]\n%s" % [Palette.hex(Palette.TEXT_DIM), entry[0], entry[1]])
	return "\n\n".join(parts)


func _print_style(button: Button, font: Font) -> void:
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", MENU_SIZE)
	var inked := _box(Palette.DARK)
	button.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT))
	button.add_theme_stylebox_override("hover", inked)
	button.add_theme_stylebox_override("pressed", inked)
	button.add_theme_stylebox_override("hover_pressed", inked)
	var outline := _box(Color.TRANSPARENT)
	outline.draw_center = false
	outline.set_border_width_all(2)
	outline.border_color = Palette.DARK
	button.add_theme_stylebox_override("focus", outline)
	for state in ["font_color", "font_focus_color"]:
		button.add_theme_color_override(state, Palette.DARK)
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Palette.SAND)


func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 4.0
	return box
