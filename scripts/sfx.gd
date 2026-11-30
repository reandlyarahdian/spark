extends Node

const SOUNDS := {
	"click": {"stream": preload("res://sfx/SFX_Button_ClickNew.ogg"), "db": 0.0, "jitter": 0.03},
	"walk": {"stream": preload("res://sfx/SFX_Action_Walk.ogg"), "db": 0.0},
	"talk": {"stream": preload("res://sfx/SFX_Action_Talk.ogg"), "db": 0.0},
	"post": {"stream": preload("res://sfx/SFX_Action_Post.ogg"), "db": 0.0},
	"work": {"stream": preload("res://sfx/SFX_Action_Work.ogg"), "db": 0.0},
	"speech": {"stream": preload("res://sfx/SFX_Action_Speech.ogg"), "db": 0.0},
	"mobilise": {"stream": preload("res://sfx/SFX_Action_Mobilise.ogg"), "db": 0.0},
	"zoom_out": {"stream": preload("res://sfx/SFX_Action_ZoomOut.ogg"), "db": 0.0},
	"zoom_in": {"stream": preload("res://sfx/SFX_Action_ZoomIn.ogg"), "db": 0.0},
	"city_number": {"stream": preload("res://sfx/SFX_Node_NumberObtained.ogg"), "db": 0.0, "jitter": 0.05},
	"to_bar": {"stream": preload("res://sfx/SFX_Node_ToBar.ogg"), "db": 0.0},
	"bar_number": {"stream": preload("res://sfx/SFX_Bar_Number.ogg"), "db": 0.0},
	"bar_money": {"stream": preload("res://sfx/SFX_Bar_Money.ogg"), "db": 0.0},
	"police": {"stream": preload("res://sfx/SFX_Event_PolicePatrol.ogg"), "db": 0.0},
	"global_condition": {"stream": preload("res://sfx/SFX_Events_GlobalCond.ogg"), "db": 0.0},
	"local_condition": {"stream": preload("res://sfx/SFX_Events_LocalCond.ogg"), "db": 0.0},
	"ending_arrested": {"stream": preload("res://sfx/SFX_Ending_Arrested.ogg"), "db": 0.0},
	"ending_crushed": {"stream": preload("res://sfx/SFX_Ending_Crushed.ogg"), "db": 0.0},
	"ending_fizzled": {"stream": preload("res://sfx/SFX_Ending_Fizzled.ogg"), "db": 0.0},
	"ending_revolution": {"stream": preload("res://sfx/SFX_Ending_Revolution.ogg"), "db": 0.0},
	"ending_martyred": {"stream": preload("res://sfx/SFX_Ending_TooLateSecret.ogg"), "db": 0.0},
	"ending_found_out": {"stream": preload("res://sfx/SFX_Ending_FoundOut.ogg"), "db": -6.0},
}

const VOICES := 16
const REPEAT_GAP_MS := 50

var _players: Array[AudioStreamPlayer] = []
var _last_start := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	if OS.has_feature("web"):
		for sound: Dictionary in SOUNDS.values():
			if not AudioServer.is_stream_registered_as_sample(sound["stream"]):
				AudioServer.register_stream_as_sample(sound["stream"])
	get_tree().node_added.connect(_on_node_added)


func play(id: String, pitch := 1.0) -> void:
	var sound: Dictionary = SOUNDS[id]
	var key := "%s %.3f" % [id, pitch]
	var now := Time.get_ticks_msec()
	if now - _last_start.get(key, -REPEAT_GAP_MS) < REPEAT_GAP_MS:
		return
	_last_start[key] = now
	var player := _free_player()
	player.stream = sound["stream"]
	player.volume_db = sound["db"]
	var jitter: float = sound.get("jitter", 0.0)
	player.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	player.play()


func _free_player() -> AudioStreamPlayer:
	var nearest_end: AudioStreamPlayer = null
	var least_left := INF
	for player in _players:
		if not player.playing:
			return player
		var left := player.stream.get_length() - player.get_playback_position()
		if left < least_left:
			least_left = left
			nearest_end = player
	return nearest_end


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button != null and not button.pressed.is_connected(_click):
		button.pressed.connect(_click)


func _click() -> void:
	play("click")
