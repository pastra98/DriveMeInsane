extends MarginContainer

signal all_seats_filled
signal seats_available
signal level_started

@onready var _seats_container: HBoxContainer = $Panel/MarginContainer/VBoxContainer/Seats
@onready var _pick_list: HBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/MarginContainer/PickList
@onready var _start_button: Button = $Panel/MarginContainer/VBoxContainer/HBoxContainer2/StartLevel

var _seats: Array[CarSeat] = []
var _cards_by_name: Dictionary = {}
var _level: Level


func _ready() -> void:
    _seats.clear()
    for child in _seats_container.get_children():
        if child is CarSeat:
            _seats.append(child as CarSeat)


func setup(passengers: Array[Passenger], target_level: Level, preselected_names: Array[String] = []) -> void:
    _level = target_level
    _cards_by_name.clear()

    if _seats.is_empty():
        for child in _seats_container.get_children():
            if child is CarSeat:
                _seats.append(child as CarSeat)

    var card_scene := load("res://gui/before_level/passenger_picker/passenger_card/PassengerCard.tscn") as PackedScene
    for passenger in passengers:
        var card := card_scene.instantiate() as PassengerCard
        card.set_passenger(passenger)
        all_seats_filled.connect(card.set_seat_button_disabled.bind(true))
        seats_available.connect(card.set_seat_button_disabled.bind(false))
        card.passenger_selected.connect(_on_card_selected)
        _pick_list.add_child(card)
        _cards_by_name[passenger.name] = card

    for seat in _seats:
        if not seat.passenger_removed.is_connected(_on_seat_removed):
            seat.passenger_removed.connect(_on_seat_removed)

    _update_seat_state()
    preselect_passengers(preselected_names)


func preselect_passengers(passenger_names: Array[String]) -> void:
    for passenger_name in passenger_names:
        var card := _cards_by_name.get(passenger_name) as PassengerCard
        if card == null or card.passenger == null:
            continue
        if _seat_passenger(card.passenger, false):
            card.hide()
            if _level != null:
                _level.add_passenger_to_player(card.passenger)


func get_occupied_seat_count() -> int:
    var count := 0
    for seat in _seats:
        if seat.is_occupied():
            count += 1
    return count


func _seat_passenger(passenger: Passenger, play_sound: bool = true) -> bool:
    for seat in _seats:
        if not seat.is_occupied():
            seat.assign_passenger(passenger)
            if play_sound:
                MusicPlayer.play_button_click()
            _update_seat_state()
            return true
    return false


func _on_card_selected(passenger: Passenger) -> void:
    if _seat_passenger(passenger, true) and _level != null:
        _level.add_passenger_to_player(passenger)


func _on_seat_removed(passenger: Passenger, seat_name: String) -> void:
    MusicPlayer.play_button_click()
    var card := _cards_by_name.get(passenger.name) as PassengerCard
    if card != null:
        card.show()
    if _level != null:
        _level.remove_passenger_from_player(passenger, seat_name)
    _update_seat_state()


func _update_seat_state() -> void:
    var occupied_count := get_occupied_seat_count()
    _start_button.disabled = (occupied_count == 0)
    if occupied_count >= _seats.size():
        all_seats_filled.emit()
    else:
        seats_available.emit()


func _on_start_level_button_down() -> void:
    MusicPlayer.play_button_click()
    level_started.emit()


func _on_back_to_main_button_down() -> void:
    MusicPlayer.play_button_click()
    get_node("/root/Main").return_to_main_menu()
