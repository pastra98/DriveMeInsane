extends AudioStreamPlayer

const FADE_DURATION: float = 0.5

var is_muted: bool = false

var main_theme: AudioStream = preload("res://audio/music/main_theme.wav")
var game_theme: AudioStream = preload("res://audio/music/game_theme.wav")

var _fade_tween: Tween


func switch_music(track_name: String) -> void:
    stop()
    match track_name:
        "main":
            stream = main_theme
        "game":
            stream = game_theme
        _:
            push_error("Unknown music track: '%s'" % track_name)


func set_music_playing(should_play: bool) -> void:
    if _fade_tween != null and _fade_tween.is_running():
        _fade_tween.kill()

    if is_muted:
        stop()
        return

    if should_play:
        volume_linear = 0.0
        play()
        _fade_tween = create_tween()
        _fade_tween.tween_property(self, "volume_linear", 1.0, FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    else:
        _fade_tween = create_tween()
        _fade_tween.tween_property(self, "volume_linear", 0.0, FADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
        _fade_tween.tween_callback(stop)


func toggle_mute() -> bool:
    is_muted = not is_muted
    set_music_playing(not is_muted)
    return is_muted


func play_button_click() -> void:
    $ButtonSound.play()
