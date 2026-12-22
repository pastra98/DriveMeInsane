class_name PassengerCard
extends MarginContainer

signal passenger_selected(passenger: Passenger)

var passenger: Passenger
var hotkey_index: int = 0

@onready var add_button: Button = $Panel/TopVBox/AddToCar


func _ready() -> void:
    if passenger == null:
        push_error("No passenger has been assigned to PassengerCard '%s' before entering tree." % name)
    if add_button != null:
        UiEffects.attach_button(add_button, false)


func set_passenger(target_passenger: Passenger) -> void:
    passenger = target_passenger
    name = passenger.name + "Card"
    $Panel/TopVBox/HBoxContainer/VBoxContainer/Name.text = passenger.name
    $Panel/TopVBox/HBoxContainer/Lore.text = passenger.lore
    $Panel/TopVBox/HBoxContainer/VBoxContainer/Effects.text = passenger.get_effects_description()
    $Panel/TopVBox/HBoxContainer/VBoxContainer/CenterContainer/PassengerPic.texture = load(passenger.get_portrait_path("happy"))


func set_seat_button_disabled(disabled: bool) -> void:
    $Panel/TopVBox/AddToCar.disabled = disabled


func set_hotkey_index(index: int) -> void:
    hotkey_index = index if (index >= 1 and index <= 9) else 0
    if hotkey_index >= 1:
        $Panel/TopVBox/AddToCar.text = "[%d] Seat" % hotkey_index
    else:
        $Panel/TopVBox/AddToCar.text = "Seat"


func get_seat_button() -> Button:
    return $Panel/TopVBox/AddToCar


func select_passenger() -> void:
    if passenger == null:
        return
    passenger_selected.emit(passenger)
    hide()


func _on_add_to_car_pressed() -> void:
    select_passenger()
