extends Node

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const ORIGIN_SCENE := "res://Origin.tscn"
const PROPAGATE_SCENE := "res://Propagate.tscn"
const PREPARE_SCENE := "res://Prepare.tscn"

const TUTORIAL_SEED := 940
const TUTORIAL_ORIGIN := "student"

const MUSIC_PATH := "res://music/dawn_without_numbers.ogg"
const MUSIC_VOLUME_DB := -6.0
const MUSIC_FADE_IN := 3.0
const SETTINGS_PATH := "user://settings.cfg"

signal music_muted_changed(muted: bool)

var run: RunState
var wipe := SceneWipe.new()
var music := AudioStreamPlayer.new()
var music_muted := false


func _ready() -> void:
	add_child(wipe)
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		music_muted = settings.get_value("audio", "music_muted", false)
	_start_music()
	new_run()
	_open_first_scene.call_deferred()


func _open_first_scene() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	if path == PROPAGATE_SCENE:
		wipe.open("PROPAGATE", _propagate_subtitle())
	elif path == PREPARE_SCENE:
		wipe.open("PREPARE", "Before round %d of %d" % [run.round_number + 1, Balance.ROUNDS])
	else:
		wipe.open("", "")


func _start_music() -> void:
	var stream := load(MUSIC_PATH) as AudioStreamOggVorbis
	if stream == null:
		push_warning("Music not found: " + MUSIC_PATH)
		return
	stream.loop = true
	music.stream = stream
	music.volume_db = -40.0
	add_child(music)
	music.play()
	music.stream_paused = music_muted
	create_tween().tween_property(music, "volume_db", MUSIC_VOLUME_DB, MUSIC_FADE_IN) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_music_muted(muted: bool) -> void:
	music_muted = muted
	music.stream_paused = muted
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("audio", "music_muted", muted)
	settings.save(SETTINGS_PATH)
	music_muted_changed.emit(muted)


func new_run(seed_value := -1, origin := Balance.DEFAULT_ORIGIN) -> void:
	run = RunState.create(seed_value, origin)


func start_new_game() -> void:
	wipe.change_scene(ORIGIN_SCENE, "", "")


func start_tutorial() -> void:
	wipe.change_scene(PROPAGATE_SCENE, "PROPAGATE", "How to play", false, func() -> void:
		new_run(TUTORIAL_SEED, TUTORIAL_ORIGIN)
		run.tutorial = true)


func begin_run(origin: String) -> void:
	wipe.change_scene(PROPAGATE_SCENE, "PROPAGATE", "Round 1 of %d" % Balance.ROUNDS, false,
			new_run.bind(-1, origin))


func to_main_menu() -> void:
	wipe.change_scene(MAIN_MENU_SCENE, "", "", true)


func finish_propagate_phase() -> void:
	wipe.change_scene(PREPARE_SCENE, "PREPARE",
			"Before round %d of %d" % [run.round_number + 1, Balance.ROUNDS])


func finish_prepare_phase() -> void:
	wipe.change_scene(PROPAGATE_SCENE, "PROPAGATE",
			"Round %d of %d" % [run.round_number + 1, Balance.ROUNDS], true, run.start_next_round)


func _propagate_subtitle() -> String:
	return "Round %d of %d" % [run.round_number, Balance.ROUNDS]
