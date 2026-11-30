class_name ConfirmDialog
extends ModalDialog

@onready var title_label: Label = %ConfirmTitle
@onready var body_label: RichTextLabel = %ConfirmBody
@onready var cancel_button: Button = %ConfirmCancelButton
@onready var ok_button: Button = %ConfirmOkButton

var _on_confirm := Callable()


func _ready() -> void:
	super()
	cancel_button.pressed.connect(close)
	ok_button.pressed.connect(_on_ok_pressed)


func ask(title: String, body: String, ok_text: String, on_confirm: Callable) -> void:
	title_label.text = title
	body_label.text = body
	ok_button.text = ok_text
	_on_confirm = on_confirm
	show()
	ok_button.grab_focus()


func close() -> void:
	_on_confirm = Callable()
	super()


func _on_ok_pressed() -> void:
	var action := _on_confirm
	close()
	if action.is_valid():
		action.call()
