class_name TooSlowEffect
extends PassengerEffect

const TICK_INTERVAL: float = 0.2
const MIN_MOVING_KPH: float = 1.0

var speed_threshold_kph: float = 0.0
var _tick_timer: float = 0.0


func _init(speed_threshold: float, delta_amount: float) -> void:
    speed_threshold_kph = speed_threshold
    insanity_delta = delta_amount
    display_name = "Too Slow"
    name = "TooSlow"


func _physics_process(delta: float) -> void:
    _tick_timer += delta
    if _tick_timer >= TICK_INTERVAL:
        _tick_timer = 0.0
        if is_car_active():
            var speed_kph := _car.get_speed_kph()
            if speed_kph > MIN_MOVING_KPH and speed_kph < speed_threshold_kph:
                insanity_triggered.emit(insanity_delta, "Too slow!!", false)


func get_description() -> String:
    return "%s:\n+%s insanity when going under %s kph." % [
        display_name,
        _format_number(insanity_delta),
        _format_number(speed_threshold_kph),
    ]
