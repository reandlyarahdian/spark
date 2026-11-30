class_name MusicButton
extends Button

@export var icon_color := Palette.SAND


func _init() -> void:
	flat = true
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(26, 20)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND


func _ready() -> void:
	pressed.connect(func() -> void: Game.set_music_muted(not Game.music_muted))
	Game.music_muted_changed.connect(_update)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	_update(Game.music_muted)


func _update(muted: bool) -> void:
	tooltip_text = "Music off. Click to turn it on." if muted else "Music on. Click to turn it off."
	queue_redraw()


func _draw() -> void:
	var color := icon_color
	color.a = 1.0 if is_hovered() else 0.7
	var c := (size / 2.0).round() + Vector2(-4, 0)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-6, -2.5), c + Vector2(-3, -2.5), c + Vector2(1, -6.5),
		c + Vector2(1, 6.5), c + Vector2(-3, 2.5), c + Vector2(-6, 2.5),
	]), color)
	if Game.music_muted:
		draw_line(c + Vector2(4, -3.5), c + Vector2(11, 3.5), color, 1.8, true)
		draw_line(c + Vector2(4, 3.5), c + Vector2(11, -3.5), color, 1.8, true)
	else:
		draw_arc(c + Vector2(1, 0), 5.0, -PI / 4.0, PI / 4.0, 8, color, 1.6, true)
		draw_arc(c + Vector2(1, 0), 9.0, -PI / 4.0, PI / 4.0, 10, color, 1.6, true)
