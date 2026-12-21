class_name CarSeat
extends VBoxContainer

signal passenger_removed(passenger: Passenger, seat_name: String)

var assigned_passenger: Passenger

@onready var remove_button: TextureButton = $RemoveSeat


func _ready() -> void:
    if remove_button != null:
        UiEffects.attach_button(remove_button, false)


func is_occupied() -> bool:
    return assigned_passenger != null


func assign_passenger(passenger: Passenger) -> void:
    assigned_passenger = passenger
    $Label.text = passenger.name
    $RemoveSeat.texture_normal = load(passenger.get_portrait_path("happy"))
    $RemoveSeat.tooltip_text = "Remove %s" % passenger.name


func clear_seat() -> void:
    assigned_passenger = null
    $Label.text = "Nobody"
    $RemoveSeat.texture_normal = load("res://passengers/ressources/nobody.png")
    $RemoveSeat.tooltip_text = "Empty seat"


func get_remove_button() -> TextureButton:
    return $RemoveSeat


func remove_if_occupied() -> bool:
    if assigned_passenger == null:
        return false
    var removed_passenger := assigned_passenger
    clear_seat()
    passenger_removed.emit(removed_passenger, name)
    return true


func _on_remove_seat_pressed() -> void:
    remove_if_occupied()
