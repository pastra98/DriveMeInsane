extends MarginContainer

var _preview_passengers: Array[Passenger] = []


func show_passengers(unlocked_passenger_ids: Array) -> void:
    var card_scene := load("res://gui/before_level/passenger_picker/passenger_card/PassengerCard.tscn") as PackedScene
    var unlock_list := $Panel/MarginContainer/VBoxContainer/ScrollContainer/MarginContainer/UnlockList

    for passenger_id in unlocked_passenger_ids:
        var passenger := Passenger.new(str(passenger_id))
        _preview_passengers.append(passenger)
        var card := card_scene.instantiate() as PassengerCard
        card.set_passenger(passenger)
        card.get_node("Panel/TopVBox/AddToCar").hide()
        unlock_list.add_child(card)


func _exit_tree() -> void:
    for passenger in _preview_passengers:
        if is_instance_valid(passenger) and not passenger.is_inside_tree():
            passenger.free()
    _preview_passengers.clear()
