class_name PosterSprite
extends Control

const ART_SIZE := Vector2(291, 394)
const SHADOW := Vector2(2, 3)

var message_id := "":
	set(value):
		if value == message_id:
			return
		message_id = value
		_texture = null if message_id.is_empty() else load(Balance.MESSAGES[message_id]["art"])
		queue_redraw()

var _texture: Texture2D


func _init(id := "", min_height := 0.0) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if min_height > 0.0:
		custom_minimum_size = Vector2(min_height * ART_SIZE.x / ART_SIZE.y, min_height).round()
	message_id = id


func art_rect() -> Rect2:
	var zoom := minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	var art_size := ART_SIZE * zoom
	return Rect2(Vector2((size.x - art_size.x) / 2.0, 0.0), art_size)


func _draw() -> void:
	if _texture == null:
		return
	var rect := art_rect()
	var zoom := rect.size.x / ART_SIZE.x
	draw_rect(Rect2(rect.position + SHADOW * minf(zoom * 2.0, 1.0), rect.size), Color(Palette.DARK, 0.3))
	draw_texture_rect(_texture, rect, false)
