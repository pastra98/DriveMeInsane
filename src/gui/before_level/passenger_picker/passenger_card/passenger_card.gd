class_name PassengerCard
extends MarginContainer

signal passenger_selected(passenger: Passenger)

var passenger: Passenger


func _ready() -> void:
    if passenger == null:
        push_error("No passenger has been assigned to PassengerCard '%s' before entering tree." % name)


func set_passenger(target_passenger: Passenger) -> void:
    passenger = target_passenger
    name = passenger.name + "Card"
    $Panel/TopVBox/HBoxContainer/VBoxContainer/Name.text = passenger.name
    $Panel/TopVBox/HBoxContainer/Lore.text = passenger.lore
    $Panel/TopVBox/HBoxContainer/VBoxContainer/Effects.text = passenger.get_effects_description()
    $Panel/TopVBox/HBoxContainer/VBoxContainer/CenterContainer/PassengerPic.texture = load(passenger.get_portrait_path("happy"))


func set_seat_button_disabled(disabled: bool) -> void:
    $Panel/TopVBox/AddToCar.disabled = disabled


func _on_add_to_car_button_down() -> void:
    if passenger == null:
        return
    passenger_selected.emit(passenger)
    hide()
