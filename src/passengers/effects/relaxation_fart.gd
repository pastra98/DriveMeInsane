class_name RelaxationFartEffect
extends PassengerEffect

var _rng := RandomNumberGenerator.new()


func _init(delta_amount: float, cooldown: float) -> void:
    _rng.randomize()
    insanity_delta = delta_amount
    cooldown_seconds = cooldown
    display_name = "Relaxation Fart"
    name = "RelaxationFart"


func _physics_process(_delta: float) -> void:
    if _passenger != null and is_zero_approx(_passenger.insanity) and not _is_on_cooldown and is_car_active():
        start_cooldown()
        var sound_stream := load("res://audio/sounds/FX_DryFart%d.wav" % _rng.randi_range(1, 2)) as AudioStream
        if sound_stream != null:
            _passenger.play_sound(sound_stream)
        await get_tree().create_timer(1.0).timeout
        if not is_inside_tree():
            return
        insanity_triggered.emit(insanity_delta, "Fart!", true)


func get_description() -> String:
    return "%s:\n+%s insanity for others when passenger farts (every %s seconds while insanity is 0)." % [
        display_name,
        _format_number(insanity_delta),
        _format_number(cooldown_seconds),
    ]
