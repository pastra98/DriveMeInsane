extends AudioStreamPlayer

const TRANS_DUR = 0.5

var base_volume = -50
var is_muted = false

var main_theme = preload("res://audio/music/main_theme.wav")
var game_theme = preload("res://audio/music/game_theme.wav")

var trans_type = 1 # TRANS_SINE
var _fade_tween: Tween


func switch_music(title: String):
    stop()
    if title == "main":
        stream = main_theme
        base_volume = -50
    elif title == "game":
        stream = game_theme
        base_volume = -40
    else:
        print("Sound not found"); breakpoint


func playback(resume: bool):
    if _fade_tween and _fade_tween.is_running():
        _fade_tween.kill()
    if is_muted: # this is set by mute_music.gd, really shitty design, no time to come up with something better
        stop()
        return
    if resume:
        volume_db = -80.0
        play()
        _fade_tween = create_tween()
        _fade_tween.tween_property(self, "volume_db", float(base_volume), TRANS_DUR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
    else:
        _fade_tween = create_tween()
        _fade_tween.tween_property(self, "volume_db", -80.0, TRANS_DUR).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
        await _fade_tween.finished
        stop()


func button_sound():
    # for now just put it here, this is all last-day hacks
    $"ButtonSound".play()
