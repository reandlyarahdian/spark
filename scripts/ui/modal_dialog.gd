class_name ModalDialog
extends Control


func _ready() -> void:
	hide()
	$Dim.gui_input.connect(_on_dim_gui_input)


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
