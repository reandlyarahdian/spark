class_name Tutorial
extends Node

var coach := CoachMark.new()
var screen: Control
var _dialogs: Array[Control] = []
var _hints: Array[Dictionary] = []
var _hints_on := false
var _waiting := Callable()
var _leave_dialog: ConfirmDialog

signal _condition_met


func _init(p_screen: Control) -> void:
	screen = p_screen


func _ready() -> void:
	screen.add_child.call_deferred(coach)
	coach.leave_pressed.connect(_on_leave_pressed)
	_start.call_deferred()


func _start() -> void:
	await until(is_idle)
	run_script()


func watch_dialogs(dialogs: Array) -> void:
	for dialog: Control in dialogs:
		_dialogs.append(dialog)
		dialog.visibility_changed.connect(_update_suspended)
		if dialog is ConfirmDialog and _leave_dialog == null:
			_leave_dialog = dialog


func run_script() -> void:
	pass


func is_idle() -> bool:
	return not Game.wipe.busy and not dialog_open()


func dialog_open() -> bool:
	for dialog in _dialogs:
		if dialog.visible:
			return true
	return false


func read(target: Variant, heading: String, body: String, next_text := "Next", layout := {}) -> void:
	await until(is_idle)
	coach.show_note(target, heading, body, CoachMark.Mode.READ, next_text, layout)
	await coach.next_pressed
	coach.clear()


func ask(target: Variant, heading: String, body: String, done: Callable, layout := {}) -> void:
	if done.call():
		return
	var todo := todo_line(target)
	if not todo.is_empty():
		body += "\n\n" + todo
	coach.show_note(target, heading, body, CoachMark.Mode.DO, "", layout)
	await until(done)
	coach.clear()


func until(condition: Callable) -> void:
	if condition.call():
		return
	_waiting = condition
	await _condition_met


func hint(condition: Callable, show: Callable) -> void:
	_hints.append({"condition": condition, "show": show})


func hints_on() -> void:
	_hints_on = true


func _process(_delta: float) -> void:
	if _waiting.is_valid() and _waiting.call():
		_waiting = Callable()
		_condition_met.emit()
		return
	if not _hints_on or coach.is_showing() or _waiting.is_valid() or not is_idle():
		return
	for i in _hints.size():
		if _hints[i]["condition"].call():
			var shown: Dictionary = _hints.pop_at(i)
			_show_hint(shown["show"])
			return


func _show_hint(show: Callable) -> void:
	_hints_on = false
	await show.call()
	_hints_on = true


func _update_suspended() -> void:
	coach.suspended = dialog_open()


func _on_leave_pressed() -> void:
	if _leave_dialog == null:
		Game.to_main_menu()
		return
	_leave_dialog.ask("Leave the tutorial?", "You go back to the main menu. Start a real game there with NEW GAME.",
			"Leave", Game.to_main_menu)


static func todo_line(target: Variant) -> String:
	if not target is Button:
		return ""
	return colored("Click [b]%s[/b]." % (target as Button).text.get_slice(" (", 0), Palette.ROSE)


static func colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [Palette.hex(color), text]


static func dim(text: String) -> String:
	return colored(text, Palette.TEXT_DIM)


static func stat(name: String) -> String:
	var colors := {
		"consciousness": Palette.CONSCIOUSNESS, "anger": Palette.ANGER, "stealth": Palette.STEALTH,
		"surveillance": Palette.SURVEILLANCE, "influence": Palette.INFLUENCE,
	}
	return "[b]%s[/b]" % colored(name, colors.get(name.to_lower(), Palette.TEXT))


static func number(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")
