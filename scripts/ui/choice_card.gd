class_name ChoiceCard
extends Button

var _box := VBoxContainer.new()
var _header := HBoxContainer.new()
var _titles := VBoxContainer.new()


func _init(card_size: Vector2, title: String, subtitle: String, usable: bool,
		unusable_tip := "Not enough AP.") -> void:
	toggle_mode = true
	custom_minimum_size = card_size
	disabled = not usable
	add_theme_stylebox_override("normal", _style(Palette.SURFACE, Palette.BORDER, 1))
	add_theme_stylebox_override("hover", _style(Palette.SURFACE_STRONG, Palette.BORDER, 1))
	var selected := _style(Palette.SURFACE_STRONG, Palette.DARK, 2)
	add_theme_stylebox_override("pressed", selected)
	add_theme_stylebox_override("hover_pressed", selected)
	add_theme_stylebox_override("disabled", _style(Palette.BACKGROUND, Color(Palette.BORDER, 0.3), 1))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if not usable:
		modulate.a = 0.45
		tooltip_text = unusable_tip

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	margin.minimum_size_changed.connect(func() -> void:
		custom_minimum_size.y = maxf(card_size.y, margin.get_combined_minimum_size().y))

	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 6)
	margin.add_child(_box)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_theme_constant_override("separation", 10)
	_box.add_child(_header)
	_titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titles.add_theme_constant_override("separation", 6)
	_header.add_child(_titles)

	var title_label := Label.new()
	title_label.text = title
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 17)
	_titles.add_child(title_label)

	if not subtitle.is_empty():
		var subtitle_label := Label.new()
		subtitle_label.text = subtitle
		subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle_label.add_theme_font_size_override("font_size", 13)
		subtitle_label.modulate = Color(1, 1, 1, 0.6)
		_titles.add_child(subtitle_label)


func add_text(bbcode: String, font_size: int, dim := false) -> void:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for style in ["normal", "bold"]:
		label.add_theme_font_size_override(style + "_font_size", font_size)
	label.text = bbcode
	if dim:
		label.modulate = Color(1, 1, 1, 0.6)
	_box.add_child(label)


func set_art(art: Control) -> void:
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_header.add_child(art)
	_header.move_child(art, 0)


static func line(label: String, value: String, color: Color) -> String:
	return "[color=%s]%s[/color]  %s" % [Palette.hex(color), label, value]


static func _style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	return style
