class_name CarSeat
extends VBoxContainer

signal passenger_removed(passenger: Passenger, seat_name: String)

var assigned_passenger: Passenger


func is_occupied() -> bool:
    return assigned_passenger != null


func assign_passenger(passenger: Passenger) -> void:
    assigned_passenger = passenger
    $Label.text = passenger.name
    $RemoveSeat.texture_normal = load(passenger.get_portrait_path("happy"))


func clear_seat() -> void:
    assigned_passenger = null
    $Label.text = "Nobody"
    $RemoveSeat.texture_normal = load("res://passengers/ressources/nobody.png")


func _on_remove_seat_button_down() -> void:
    if assigned_passenger != null:
        var removed_passenger := assigned_passenger
        clear_seat()
        passenger_removed.emit(removed_passenger, name)
