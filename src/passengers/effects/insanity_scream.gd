class_name InsanityScreamEffect
extends PassengerEffect


func _init(delta_amount: float) -> void:
    insanity_delta = delta_amount
    display_name = "Insanity Scream"
    name = "InsanityScream"


func _on_context_bound() -> void:
    if _passenger != null and not _passenger.raging_started.is_connected(_on_passenger_raging):
        _passenger.raging_started.connect(_on_passenger_raging)


func _on_passenger_raging(_passenger_name: String, _points: int) -> void:
    await get_tree().create_timer(1.0).timeout
    if not is_inside_tree():
        return
    insanity_triggered.emit(insanity_delta, "Loud scream!", true)


func get_description() -> String:
    return "%s:\n+%s insanity for all passengers when at full insanity." % [
        display_name,
        _format_number(insanity_delta),
    ]
