extends AudioStreamPlayer

signal mute_changed(is_muted: bool)

const FADE_DURATION: float = 0.5
const DUCK_DURATION: float = 0.2
const PAUSED_DUCK_VOLUME: float = 0.45

var is_muted: bool = false

var main_theme: AudioStream = preload("res://audio/music/main_theme.wav")
var game_theme: AudioStream = preload("res://audio/music/game_theme.wav")

var _fade_tween: Tween
var _desired_playing: bool = true
var _current_track: String = "main"
var _is_paused_ducked: bool = false

@onready var _button_sound: AudioStreamPlayer = get_node_or_null("ButtonSound")
@onready var _hover_sound: AudioStreamPlayer = get_node_or_null("HoverSound")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if stream == game_theme:
		_current_track = "game"
	else:
		_current_track = "main"
	_sync_music_bus_mute()


func _sync_music_bus_mute() -> void:
	var bus_idx := AudioServer.get_bus_index("Music")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, is_muted)


func _get_stream_for_track(track_name: String) -> AudioStream:
	match track_name:
		"main":
			return main_theme
		"game":
			return game_theme
		_:
			return null


func _get_target_volume() -> float:
	return PAUSED_DUCK_VOLUME if _is_paused_ducked else 1.0


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


func switch_music(track_name: String) -> void:
	var next_stream := _get_stream_for_track(track_name)
	if next_stream == null:
		push_error("Unknown music track: '%s'" % track_name)
		return
	stop()
	_current_track = track_name
	stream = next_stream


func set_music_playing(should_play: bool) -> void:
	_desired_playing = should_play
	_kill_fade_tween()

	if is_muted:
		stop()
		return

	if should_play:
		if stream == null:
			stream = _get_stream_for_track(_current_track)
		if not playing:
			volume_linear = 0.0
			play()
		_fade_tween = create_tween()
		_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade_tween.tween_property(self, "volume_linear", _get_target_volume(), FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		if not playing:
			return
		_fade_tween = create_tween()
		_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_fade_tween.tween_property(self, "volume_linear", 0.0, FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_fade_tween.tween_callback(stop)


func ensure_track_playing(track_name: String) -> void:
	_desired_playing = true
	_kill_fade_tween()

	var desired_stream := _get_stream_for_track(track_name)
	if desired_stream == null:
		push_error("Unknown music track: '%s'" % track_name)
		return

	if _current_track != track_name or stream != desired_stream:
		stop()
		_current_track = track_name
		stream = desired_stream

	if is_muted:
		stop()
		return

	if not playing:
		volume_linear = 0.0
		play()
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(self, "volume_linear", _get_target_volume(), FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func toggle_mute() -> bool:
	is_muted = not is_muted
	_sync_music_bus_mute()
	set_music_playing(_desired_playing)
	mute_changed.emit(is_muted)
	return is_muted


func set_paused_ducking(paused: bool) -> void:
	if _is_paused_ducked == paused:
		return
	_is_paused_ducked = paused
	if is_muted or not _desired_playing or not playing:
		return
	_kill_fade_tween()
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(self, "volume_linear", _get_target_volume(), DUCK_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func play_button_click() -> void:
	if _button_sound != null:
		_button_sound.play()


func play_button_hover() -> void:
	if _hover_sound != null:
		_hover_sound.play()
