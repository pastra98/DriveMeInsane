class_name HatesRedEffect
extends PassengerEffect


func _init(delta_amount: float, cooldown: float) -> void:
    insanity_delta = delta_amount
    cooldown_seconds = cooldown
    display_name = "Hates Red"
    name = "HatesRed"


func _on_context_bound() -> void:
    if is_instance_valid(_car) and not _car.destructible_hit.is_connected(_on_destructible_hit):
        _car.destructible_hit.connect(_on_destructible_hit)


func _on_destructible_hit(_destructible: Node) -> void:
    if not _is_on_cooldown:
        insanity_triggered.emit(insanity_delta, "Red!!!", false)
        start_cooldown()


func get_description() -> String:
    return "%s:\n+%s insanity whenever you crash into a stop sign or street prop." % [
        display_name,
        _format_number(insanity_delta),
    ]
