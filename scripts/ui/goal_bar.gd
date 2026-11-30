class_name GoalBar
extends ProgressBar

@export var goal := 65.0:
	set(new_goal):
		goal = new_goal
		_update_look()
@export var below_goal: StringName = &"BarConsciousness"
@export var at_goal: StringName = &"BarConsciousnessReached"
@export var line_color := Palette.DARK
@export var line_width := 2.0
@export var line_overhang := 4.0


func _ready() -> void:
	value_changed.connect(func(_new_value: float) -> void: _update_look())
	_update_look()


func _update_look() -> void:
	theme_type_variation = at_goal if value >= goal else below_goal
	queue_redraw()


func _draw() -> void:
	var x := size.x * clampf(inverse_lerp(min_value, max_value, goal), 0.0, 1.0)
	draw_line(Vector2(x, -line_overhang), Vector2(x, size.y + line_overhang), line_color, line_width)
