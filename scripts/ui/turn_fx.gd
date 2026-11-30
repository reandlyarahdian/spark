class_name TurnFx
extends Control

signal finished
signal skip_requested

const FONT_SIZE := 15
const OUTLINE_SIZE := 5
const RISE_DISTANCE := 22.0
const FLY_ARC := 50.0

var speed := 1.0
var blocking := false:
	set(value):
		blocking = value
		mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE

var _items: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


func rise(text: String, color: Color, at: Vector2, delay: float, duration: float,
		font_size := FONT_SIZE, on_start := Callable()) -> void:
	_add({"kind": "rise", "text": text, "color": color, "from": at,
			"delay": delay, "duration": duration, "font_size": font_size, "on_start": on_start})


func fly(text: String, color: Color, from: Vector2, to: Vector2, delay: float,
		duration: float, on_land := Callable(), on_start := Callable()) -> void:
	_add({"kind": "fly", "text": text, "color": color, "from": from, "to": to,
			"delay": delay, "duration": duration, "on_land": on_land, "on_start": on_start})


func wait() -> void:
	if not _items.is_empty():
		await finished


func _add(item: Dictionary) -> void:
	item["time"] = 0.0
	_items.append(item)
	set_process(true)


func _gui_input(event: InputEvent) -> void:
	if blocking and event is InputEventMouseButton and event.pressed:
		skip_requested.emit()
		accept_event()


func _process(delta: float) -> void:
	var still_playing: Array[Dictionary] = []
	for item in _items:
		item["time"] += delta * speed
		var on_start: Callable = item.get("on_start", Callable())
		if on_start.is_valid() and item["time"] >= item["delay"]:
			item.erase("on_start")
			on_start.call()
		if item["time"] < item["delay"] + item["duration"]:
			still_playing.append(item)
		elif item["kind"] == "fly" and item["on_land"].is_valid():
			item["on_land"].call()
	_items = still_playing
	queue_redraw()
	if _items.is_empty():
		set_process(false)
		finished.emit()


func _draw() -> void:
	var font := get_theme_default_font()
	for item in _items:
		var t: float = (item["time"] - item["delay"]) / item["duration"]
		if t < 0.0:
			continue
		var pos: Vector2
		var color: Color = item["color"]
		if item["kind"] == "rise":
			pos = item["from"] + Vector2(0, -RISE_DISTANCE * ease(t, 0.4))
			color.a = 1.0 - smoothstep(0.6, 1.0, t)
		else:
			var e := ease(t, -2.0)
			pos = (item["from"] as Vector2).lerp(item["to"], e) + Vector2(0, -sin(t * PI) * FLY_ARC)
		var text: String = item["text"]
		var font_size: int = item.get("font_size", FONT_SIZE)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := pos - Vector2(width / 2.0, -font.get_ascent(font_size) / 2.0)
		var outline := Color(Palette.BACKGROUND, color.a)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE_SIZE, outline)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
