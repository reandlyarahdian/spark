class_name EventDialog
extends ModalDialog

signal dismissed

const START_SCALE := Vector2(0.03, 0.03)
const LINE_HEIGHT := 0.03
const STRETCH_TIME := 0.2
const OPEN_TIME := 0.25
const TEXT_FADE_TIME := 0.15

@onready var kicker_label: Label = %EventKicker
@onready var title_label: Label = %EventTitle
@onready var body_label: RichTextLabel = %EventBody
@onready var ok_button: Button = %EventOkButton
@onready var center: Control = $CenterContainer
@onready var content: Control = $CenterContainer/PanelContainer/MarginContainer
@onready var dim: Control = $Dim

var _tween: Tween


func _ready() -> void:
	super()
	ok_button.pressed.connect(close)


func announce(condition_id: String, turns: int) -> void:
	var cond: Dictionary = Balance.CONDITIONS[condition_id]
	kicker_label.text = "THINGS SETTLE DOWN" if condition_id == "normal" else "BREAKING NEWS"
	title_label.text = cond["name"]

	var lines := PackedStringArray([cond["description"], ""])
	lines.append_array(effect_lines(cond))
	lines.append("")
	lines.append(_lasts(turns))
	body_label.text = "\n".join(lines)
	Sfx.play("global_condition")
	_open()


func announce_local(event: LocalEvent, city: CityGraph, with_sound := true) -> void:
	kicker_label.text = "LOCAL NEWS"
	title_label.text = event.headline(city)
	var lines := PackedStringArray([event.description, ""])
	lines.append_array(event.details(Game.run))
	lines.append("")
	lines.append(_lasts(event.turns_left))
	body_label.text = "\n".join(lines)
	if with_sound:
		Sfx.play("local_condition")
	_open()


func announce_text(kicker: String, title: String, body: String) -> void:
	kicker_label.text = kicker
	title_label.text = title
	body_label.text = body
	_open()


static func _lasts(turns: int) -> String:
	return "[color=%s]Lasts %d turn%s[/color]" % [Palette.hex(Palette.TEXT_DIM), turns, "" if turns == 1 else "s"]


func _open() -> void:
	if _tween:
		_tween.kill()
	center.scale = START_SCALE
	content.modulate.a = 0.0
	dim.modulate.a = 0.0
	show()
	ok_button.grab_focus()
	_play_open()


func _play_open() -> void:
	center.pivot_offset = center.size / 2.0
	_tween = create_tween()
	_tween.tween_property(dim, "modulate:a", 1.0, STRETCH_TIME)
	_tween.parallel().tween_property(center, "scale", Vector2(1.0, LINE_HEIGHT), STRETCH_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(center, "scale:y", 1.0, OPEN_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(content, "modulate:a", 1.0, TEXT_FADE_TIME)


func wait_dismissed() -> void:
	if visible:
		await dismissed


func close() -> void:
	if not visible:
		return
	super()
	dismissed.emit()


static func effect_lines(cond: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	if cond["anger_drift"] != 0.0:
		lines.append("%s in every city  %+.1f / turn" % [_colored("Anger", Palette.ANGER), cond["anger_drift"]])
	if cond["surveillance_drift"] != 0.0:
		lines.append("%s in every city  %+.1f / turn" % [
				_colored("Surveillance", Palette.SURVEILLANCE), cond["surveillance_drift"]])
	if cond["stealth_mult"] != 1.0:
		lines.append("%s cost of actions  ×%s" % [_colored("Stealth", Palette.STEALTH), _number(cond["stealth_mult"])])
	if cond["stealth_drain"] > 0.0:
		lines.append("%s  -%s every turn" % [_colored("Stealth", Palette.STEALTH),
				_number(Game.run.stealth_loss(cond["stealth_drain"]))])
	if cond["recruit_mult"] != 1.0:
		lines.append("Recruit chance  ×%s" % _number(cond["recruit_mult"]))
	if cond["wage_mult"] != 1.0:
		lines.append("Wages  ×%s" % _number(cond["wage_mult"]))
	if cond.get("work_stealth_mult", 1.0) != 1.0:
		lines.append("%s back from WORK  ×%s" % [_colored("Stealth", Palette.STEALTH), _number(cond["work_stealth_mult"])])
	if cond["price_mult"] != 1.0:
		lines.append("Prices  ×%s  (Prepare phase)" % _number(cond["price_mult"]))
	if cond.get("money_theft", 0.0) > 0.0:
		lines.append("Money  -%d%% every turn" % roundi(cond["money_theft"] * 100.0))
	if cond.get("poster_mult", 1.0) != 1.0:
		lines.append("Posters put up now  effect ×%s" % _number(cond["poster_mult"]))
	if cond.get("walk_ap_mult", 1.0) != 1.0:
		lines.append("WALK  ×%s AP" % _number(cond["walk_ap_mult"]))
	if cond.get("free_walks", 0) > 0:
		lines.append("First WALK each turn  free" if cond["free_walks"] == 1 else
				"First %d WALKs each turn  free" % cond["free_walks"])
	if cond.get("patrols_hold", false):
		lines.append("Police patrols  hold their posts")
	if cond.has("check_stealth"):
		lines.append("Police check  %s -%s" % [_colored("Stealth", Palette.STEALTH),
				_number(Game.run.stealth_loss(Balance.patrol_check_stealth(cond)))])
	if cond.get("walk_in_stealth", 0.0) > 0.0:
		lines.append("Walking into a patrol  %s -%s" % [_colored("Stealth", Palette.STEALTH),
				_number(Game.run.stealth_loss(Balance.patrol_walk_in_stealth(cond)))])
	return lines


static func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [Palette.hex(color), text]


static func _number(value: float) -> String:
	return str(snappedf(value, 0.01)).trim_suffix(".0")
