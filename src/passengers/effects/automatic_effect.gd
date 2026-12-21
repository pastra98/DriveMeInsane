class_name AutomaticEffect
extends PassengerEffect

var reason_message: String = ""
var is_broadcasting: bool = false


func _init(message: String, broadcast: bool, delta_amount: float, cooldown: float) -> void:
    reason_message = message
    is_broadcasting = broadcast
    insanity_delta = delta_amount
    cooldown_seconds = cooldown
    display_name = "Automatic Effect"
    name = "AutomaticEffect"


func _physics_process(_delta: float) -> void:
    if not _is_on_cooldown and is_car_active():
        insanity_triggered.emit(insanity_delta, reason_message, is_broadcasting)
        if is_broadcasting:
            insanity_triggered.emit(insanity_delta, reason_message, false)
        start_cooldown()


func get_description() -> String:
    var sign_prefix := "+" if insanity_delta > 0.0 else ""
    var broadcast_suffix := ". Also changes everyone else's insanity." if is_broadcasting else "."
    return "%s:\n%s%s insanity every %s seconds%s" % [
        display_name,
        sign_prefix,
        _format_number(insanity_delta),
        _format_number(cooldown_seconds),
        broadcast_suffix,
    ]
