class_name DriftHaterEffect
extends PassengerEffect

const TICK_INTERVAL: float = 0.2

var _tick_timer: float = 0.0


func _init(delta_amount: float) -> void:
    insanity_delta = delta_amount
    display_name = "Drift Hater"
    name = "DriftHater"


func _physics_process(delta: float) -> void:
    _tick_timer += delta
    if _tick_timer >= TICK_INTERVAL:
        _tick_timer = 0.0
        if is_car_active() and _car.is_drifting():
            insanity_triggered.emit(insanity_delta, "I hate screeching!!", false)


func get_description() -> String:
    return "%s:\n+%s insanity while drifting (use SPACE for handbrake)." % [
        display_name,
        _format_number(insanity_delta),
    ]
