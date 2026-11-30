class_name DistrictDialog
extends ModalDialog

signal walk_requested(location_id: int)

const BAR_HEIGHT := 16.0
const BAR_WIDTH := 240.0

@onready var title_label: Label = %DistrictTitle
@onready var info_label: RichTextLabel = %DistrictInfo
@onready var bars: GridContainer = %DistrictBars
@onready var body_label: RichTextLabel = %DistrictBody
@onready var close_button: Button = %DistrictCloseButton
@onready var walk_button: Button = %DistrictWalkButton

var _location_id := -1


func _ready() -> void:
	super()
	close_button.pressed.connect(close)
	walk_button.pressed.connect(_on_walk_pressed)


func open(location_id: int, title: String, info: String, stats: Array[Dictionary], body: String,
		walk_text: String, walk_blocked: String) -> void:
	_location_id = location_id
	title_label.text = title
	info_label.text = info
	for child in bars.get_children():
		bars.remove_child(child)
		child.queue_free()
	for stat in stats:
		_add_bar(stat)
	body_label.text = body
	body_label.visible = not body.is_empty()

	walk_button.visible = not walk_text.is_empty()
	walk_button.text = walk_text
	walk_button.disabled = not walk_blocked.is_empty()
	walk_button.tooltip_text = walk_blocked
	close_button.text = "Close" if walk_button.visible else "OK"
	show()
	(close_button if walk_button.disabled or not walk_button.visible else walk_button).grab_focus()


func _add_bar(stat: Dictionary) -> void:
	var label := Label.new()
	label.text = stat["label"]
	label.add_theme_color_override("font_color", stat["color"])
	label.add_theme_font_size_override("font_size", 15)
	bars.add_child(label)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = Balance.STAT_MAX
	bar.value = stat["value"]
	bar.add_theme_stylebox_override("fill", _box(stat["color"]))
	if stat.has("track"):
		bar.add_theme_stylebox_override("background", _box(stat["track"]))
	bars.add_child(bar)

	var value := RichTextLabel.new()
	value.bbcode_enabled = true
	value.fit_content = true
	value.scroll_active = false
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.add_theme_font_size_override("normal_font_size", 15)
	value.add_theme_font_size_override("bold_font_size", 15)
	value.text = stat["text"]
	bars.add_child(value)


static func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(3)
	return box


func close() -> void:
	_location_id = -1
	super()


func _on_walk_pressed() -> void:
	var id := _location_id
	close()
	walk_requested.emit(id)
