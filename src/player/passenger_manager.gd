class_name PassengerManager
extends Node2D


func broadcast_insanity_change(source_passenger: Passenger, delta_insanity: float, reason: String) -> void:
    for child in get_children():
        if child is Passenger and child != source_passenger:
            (child as Passenger).apply_insanity_change(delta_insanity, reason, false)


func get_passengers() -> Array[Passenger]:
    var result: Array[Passenger] = []
    for child in get_children():
        if child is Passenger:
            result.append(child as Passenger)
    return result
