class_name CarSeat
extends VBoxContainer

signal passenger_removed(passenger: Passenger, seat_name: String)

var assigned_passenger: Passenger
var assigned_hotkey: int = 0

@onready var remove_button: TextureButton = $RemoveSeat


func _ready() -> void:
    if remove_button != null:
        UiEffects.attach_button(remove_button, false)


func is_occupied() -> bool:
    return assigned_passenger != null


func assign_passenger(passenger: Passenger, hotkey_index: int = 0) -> void:
    assigned_passenger = passenger
    assigned_hotkey = hotkey_index if (hotkey_index >= 1 and hotkey_index <= 9) else 0
    _update_occupied_labels()
    $RemoveSeat.texture_normal = load(passenger.get_portrait_path("happy"))


func set_hotkey_index(hotkey_index: int) -> void:
    assigned_hotkey = hotkey_index if (hotkey_index >= 1 and hotkey_index <= 9) else 0
    if assigned_passenger != null:
        _update_occupied_labels()


func _update_occupied_labels() -> void:
    if assigned_passenger == null:
        return
    if assigned_hotkey >= 1:
        $Label.text = "[%d] %s" % [assigned_hotkey, assigned_passenger.name]
        $RemoveSeat.tooltip_text = "[%d] Remove %s" % [assigned_hotkey, assigned_passenger.name]
    else:
        $Label.text = assigned_passenger.name
        $RemoveSeat.tooltip_text = "Remove %s" % assigned_passenger.name


func clear_seat() -> void:
    assigned_passenger = null
    assigned_hotkey = 0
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
