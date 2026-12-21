class_name TooFastEffect
extends PassengerEffect

const TICK_INTERVAL: float = 0.2

var speed_threshold_kph: float = 0.0
var _tick_timer: float = 0.0


func _init(speed_threshold: float, delta_amount: float) -> void:
    speed_threshold_kph = speed_threshold
    insanity_delta = delta_amount
    display_name = "Too Fast"
    name = "TooFast"


func _physics_process(delta: float) -> void:
    _tick_timer += delta
    if _tick_timer >= TICK_INTERVAL:
        _tick_timer = 0.0
        if is_car_active() and _car.get_speed_kph() > speed_threshold_kph:
            insanity_triggered.emit(insanity_delta, "Too fast!!", false)


func get_description() -> String:
    return "%s:\n+%s insanity when going over %s kph." % [
        display_name,
        _format_number(insanity_delta),
        _format_number(speed_threshold_kph),
    ]
