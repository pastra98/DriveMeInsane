extends MarginContainer

signal closed

var _preview_passengers: Array[Passenger] = []
var _is_closed: bool = false

@onready var _panel: Panel = $Panel
@onready var _header_label: Label = $Panel/MarginContainer/VBoxContainer/HBoxContainer/Label
@onready var _close_button: TextureButton = $Panel/MarginContainer/VBoxContainer/HBoxContainer/CloseWindowButton


func _ready() -> void:
    if _close_button != null:
        UiEffects.attach_button(_close_button, true)
        UiEffects.focus_silent(_close_button)

    if _panel != null:
        _panel.pivot_offset = _panel.size * 0.5
        _panel.scale = Vector2(0.90, 0.90)
        var panel_tween := create_tween()
        panel_tween.tween_property(_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

    if _header_label != null:
        _header_label.pivot_offset = _header_label.size * 0.5
        _header_label.scale = Vector2(0.86, 0.86)
        var header_tween := create_tween()
        header_tween.tween_property(_header_label, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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


func close() -> void:
    if _is_closed:
        return
    _is_closed = true
    closed.emit()


func _on_close_window_button_pressed() -> void:
    close()


func _input(event: InputEvent) -> void:
    if _is_closed or not is_visible_in_tree():
        return
    if event is InputEventKey:
        var key_event := event as InputEventKey
        if not key_event.pressed or key_event.echo:
            return
        if (
            key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]
            or key_event.is_action_pressed("ui_accept")
            or key_event.is_action_pressed("ui_cancel")
        ):
            get_viewport().set_input_as_handled()
            MusicPlayer.play_button_click()
            close()
    elif (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")) and not event.is_echo():
        get_viewport().set_input_as_handled()
        MusicPlayer.play_button_click()
        close()


func _exit_tree() -> void:
    for passenger in _preview_passengers:
        if is_instance_valid(passenger) and not passenger.is_inside_tree():
            passenger.free()
    _preview_passengers.clear()
