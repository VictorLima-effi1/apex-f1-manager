extends Node

const MAIN_MENU_MUSIC_PATH := "res://sounds/main_menu_music.mp3"
const DASHBOARD_MUSIC_PATH := "res://sounds/Dashboard_music.mp3"
const BUTTON_SOUND_PATH := "res://sounds/botton_sound.ogg"
const PIT_STOP_SOUND_PATH := "res://sounds/pitstop_sound.mp3"

var player: AudioStreamPlayer
var button_player: AudioStreamPlayer
var button_sound_stream: AudioStream
var pit_stop_sound_stream: AudioStream
var current_track_path: String = ""

func _ready() -> void:
	player = AudioStreamPlayer.new()
	add_child(player)
	player.finished.connect(_on_track_finished)
	button_player = AudioStreamPlayer.new()
	add_child(button_player)
	button_sound_stream = load(BUTTON_SOUND_PATH) as AudioStream
	if button_sound_stream == null:
		push_error("Não foi possível carregar o som dos botões: %s" % BUTTON_SOUND_PATH)
	else:
		button_player.stream = button_sound_stream
	pit_stop_sound_stream = load(PIT_STOP_SOUND_PATH) as AudioStream
	if pit_stop_sound_stream == null:
		push_error("Não foi possível carregar o som de chamada aos boxes: %s" % PIT_STOP_SOUND_PATH)
	get_tree().node_added.connect(_on_tree_node_added)
	set_music_volume(Database.music_volume)
	set_button_sound_volume(Database.button_sound_volume)

func play_main_menu_music() -> void:
	_play_track(MAIN_MENU_MUSIC_PATH)

func play_dashboard_music() -> void:
	_play_track(DASHBOARD_MUSIC_PATH)

func set_music_volume(volume: float) -> void:
	var normalized_volume := clampf(volume, 0.0, 1.0)
	player.volume_db = linear_to_db(normalized_volume) if normalized_volume > 0.0 else -80.0

func set_button_sound_volume(volume: float) -> void:
	var normalized_volume := clampf(volume, 0.0, 1.0)
	button_player.volume_db = linear_to_db(normalized_volume) if normalized_volume > 0.0 else -80.0

func play_pit_stop_sound() -> void:
	if pit_stop_sound_stream == null:
		return
	button_player.stop()
	button_player.stream = pit_stop_sound_stream
	button_player.play()

func set_pit_stop_button(button: Button) -> void:
	button.set_meta("uses_pit_stop_sound", true)

func _on_tree_node_added(node: Node) -> void:
	if node is Button:
		var button := node as Button
		if bool(button.get_meta("uses_pit_stop_sound", false)):
			return
		if not button.pressed.is_connected(_play_button_sound):
			button.pressed.connect(_play_button_sound)

func _play_button_sound() -> void:
	if button_sound_stream != null:
		button_player.stream = button_sound_stream
		button_player.play()

func _play_track(track_path: String) -> void:
	if current_track_path == track_path and player.playing:
		return
	if not ResourceLoader.exists(track_path):
		push_error("Arquivo de música não encontrado: %s" % track_path)
		return

	var stream := load(track_path) as AudioStreamMP3
	if stream == null:
		push_error("Não foi possível carregar a música: %s" % track_path)
		return

	player.stop()
	stream.loop = true
	player.stream = stream
	current_track_path = track_path
	player.play()

func _on_track_finished() -> void:
	if player.stream != null:
		player.play()
