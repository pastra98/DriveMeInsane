extends MarginContainer

signal all_seats_filled
signal seats_available
signal level_started

@onready var _seats_container: HBoxContainer = $Panel/MarginContainer/VBoxContainer/Seats
@onready var _scroll_container: ScrollContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer
@onready var _pick_list: HBoxContainer = $Panel/MarginContainer/VBoxContainer/ScrollContainer/MarginContainer/PickList
@onready var _start_button: Button = $Panel/MarginContainer/VBoxContainer/HBoxContainer2/StartLevel
@onready var _back_button: Button = $Panel/MarginContainer/VBoxContainer/HBoxContainer2/BackToMain
@onready var _anger_preview: AngerPreview = get_node_or_null("Panel/MarginContainer/VBoxContainer/Seats/AngerPreview")

var _seats: Array[CarSeat] = []
var _cards_by_name: Dictionary = {}
var _ordered_cards: Array[PassengerCard] = []
var _level: Level
var _had_preselected: bool = false
var _tutorial_closed_frame: int = -1


func _ready() -> void:
    _seats.clear()
    for child in _seats_container.get_children():
        if child is CarSeat:
            _seats.append(child as CarSeat)
    if _start_button != null:
        UiEffects.attach_button(_start_button, true)
        _start_button.focus_entered.connect(_preview_seated_crew)
        _start_button.mouse_entered.connect(_preview_seated_crew)
    if _back_button != null:
        UiEffects.attach_button(_back_button, true)
        _back_button.focus_entered.connect(_preview_seated_crew)
        _back_button.mouse_entered.connect(_preview_seated_crew)
    var tutorial := get_node_or_null("../PickerTutorial") as AcceptDialog
    if tutorial != null and not tutorial.visibility_changed.is_connected(_on_picker_tutorial_visibility_changed):
        tutorial.visibility_changed.connect(_on_picker_tutorial_visibility_changed.bind(tutorial))


func _on_picker_tutorial_visibility_changed(tutorial: AcceptDialog) -> void:
    if is_instance_valid(tutorial) and not tutorial.visible:
        _tutorial_closed_frame = Engine.get_frames_drawn()


func setup(passengers: Array[Passenger], target_level: Level, preselected_names: Array[String] = []) -> void:
    _level = target_level
    _cards_by_name.clear()
    _ordered_cards.clear()
    _had_preselected = not preselected_names.is_empty()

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
        _ordered_cards.append(card)
        card.set_hotkey_index(_ordered_cards.size() if _ordered_cards.size() <= 9 else 0)
        _wire_card_signals(card)

    for seat in _seats:
        if not seat.passenger_removed.is_connected(_on_seat_removed):
            seat.passenger_removed.connect(_on_seat_removed)
        var remove_btn := seat.get_remove_button()
        if remove_btn != null:
            if not remove_btn.focus_entered.is_connected(_on_seat_focused_or_hovered.bind(seat)):
                remove_btn.focus_entered.connect(_on_seat_focused_or_hovered.bind(seat))
            if not remove_btn.mouse_entered.is_connected(_on_seat_focused_or_hovered.bind(seat)):
                remove_btn.mouse_entered.connect(_on_seat_focused_or_hovered.bind(seat))
            if not remove_btn.mouse_exited.is_connected(_preview_seated_crew):
                remove_btn.mouse_exited.connect(_preview_seated_crew)

    _update_seat_state()
    preselect_passengers(preselected_names)
    _refresh_card_hotkeys_and_neighbors()
    _preview_seated_crew()
    focus_default_control()


func _wire_card_signals(card: PassengerCard) -> void:
    card.mouse_entered.connect(_on_card_focused_or_hovered.bind(card))
    card.mouse_exited.connect(_preview_seated_crew)
    var btn := card.get_seat_button()
    if btn != null:
        btn.focus_entered.connect(_on_card_focused_or_hovered.bind(card))
        btn.mouse_entered.connect(_on_card_focused_or_hovered.bind(card))
        btn.focus_entered.connect(_ensure_card_visible.bind(card))


func _ensure_card_visible(card: PassengerCard) -> void:
    if is_instance_valid(_scroll_container) and is_instance_valid(card) and card.is_inside_tree():
        _scroll_container.call_deferred("ensure_control_visible", card)


func _on_card_focused_or_hovered(card: PassengerCard) -> void:
    if _anger_preview != null and is_instance_valid(card) and card.passenger != null:
        _anger_preview.preview_passengers([card.passenger])


func _on_seat_focused_or_hovered(seat: CarSeat) -> void:
    if _anger_preview == null or not is_instance_valid(seat):
        return
    if seat.is_occupied() and is_instance_valid(seat.assigned_passenger):
        _anger_preview.preview_passengers([seat.assigned_passenger])
    else:
        _preview_seated_crew()


func get_seated_passengers() -> Array[Passenger]:
    var seated: Array[Passenger] = []
    for seat in _seats:
        if seat.is_occupied() and is_instance_valid(seat.assigned_passenger):
            seated.append(seat.assigned_passenger)
    return seated


func _preview_seated_crew() -> void:
    if _anger_preview != null:
        _anger_preview.preview_passengers(get_seated_passengers())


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


func get_visible_cards() -> Array[PassengerCard]:
    var visible_cards: Array[PassengerCard] = []
    for card in _ordered_cards:
        if is_instance_valid(card) and card.visible:
            visible_cards.append(card)
    return visible_cards


func focus_default_control() -> void:
    if _had_preselected and get_occupied_seat_count() > 0 and _start_button != null and not _start_button.disabled:
        UiEffects.focus_silent(_start_button)
        return
    var visible_cards := get_visible_cards()
    if not visible_cards.is_empty():
        var btn := visible_cards[0].get_seat_button()
        if btn != null and not btn.disabled:
            UiEffects.focus_silent(btn)
            return
    if _start_button != null and not _start_button.disabled:
        UiEffects.focus_silent(_start_button)
    elif _back_button != null:
        UiEffects.focus_silent(_back_button)


func _is_tutorial_open() -> bool:
    var tutorial := get_node_or_null("../PickerTutorial") as AcceptDialog
    return tutorial != null and tutorial.visible


func _play_click_sound() -> void:
    var music := get_node_or_null("/root/MusicPlayer") if is_inside_tree() else null
    if music != null and music.has_method("play_button_click"):
        music.play_button_click()


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or _is_tutorial_open() or Engine.get_frames_drawn() <= _tutorial_closed_frame:
        return
    if not (event is InputEventKey):
        return
    var key_event := event as InputEventKey
    if not key_event.pressed or key_event.echo:
        return

    var code := key_event.keycode
    if code == KEY_ESCAPE and not key_event.ctrl_pressed and not key_event.alt_pressed and not key_event.meta_pressed:
        get_viewport().set_input_as_handled()
        _play_click_sound()
        _on_back_to_main_pressed()
        return

    if code == KEY_BACKSPACE and not key_event.ctrl_pressed and not key_event.alt_pressed and not key_event.meta_pressed:
        get_viewport().set_input_as_handled()
        _unseat_last_occupied()
        return

    if ((code == KEY_S and not key_event.ctrl_pressed and not key_event.alt_pressed and not key_event.meta_pressed and not key_event.shift_pressed)
        or ((code == KEY_ENTER or code == KEY_KP_ENTER) and key_event.ctrl_pressed)):
        if get_occupied_seat_count() >= 1:
            get_viewport().set_input_as_handled()
            _play_click_sound()
            _on_start_level_pressed()
        return

    if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
        return

    var digit := _extract_digit_from_key_event(key_event)
    if digit >= 1 and digit <= 9:
        get_viewport().set_input_as_handled()
        if key_event.shift_pressed:
            if digit <= _seats.size():
                _seats[digit - 1].remove_if_occupied()
        else:
            _toggle_passenger_by_hotkey(digit)


func _extract_digit_from_key_event(key_event: InputEventKey) -> int:
    var digit := _keycode_to_digit(key_event.keycode)
    if digit >= 1:
        return digit
    digit = _keycode_to_digit(key_event.physical_keycode)
    if digit >= 1:
        return digit
    digit = _keycode_to_digit(key_event.key_label)
    if digit >= 1:
        return digit
    if key_event.unicode >= 49 and key_event.unicode <= 57:
        return key_event.unicode - 48
    return 0


func _keycode_to_digit(code: Key) -> int:
    if code >= KEY_1 and code <= KEY_9:
        return int(code) - int(KEY_1) + 1
    if code >= KEY_KP_1 and code <= KEY_KP_9:
        return int(code) - int(KEY_KP_1) + 1
    return 0


func _get_hotkey_for_passenger(passenger: Passenger) -> int:
    if passenger == null:
        return 0
    var card := _cards_by_name.get(passenger.name) as PassengerCard
    if card != null and card.hotkey_index >= 1:
        return card.hotkey_index
    var idx := _ordered_cards.find(card) if card != null else -1
    if idx >= 0 and idx < 9:
        return idx + 1
    return 0


func _toggle_passenger_by_hotkey(digit: int) -> void:
    var idx := digit - 1
    if idx < 0 or idx >= _ordered_cards.size():
        return
    var card := _ordered_cards[idx]
    if not is_instance_valid(card) or card.passenger == null:
        return
    for seat in _seats:
        if seat.is_occupied() and seat.assigned_passenger == card.passenger:
            seat.remove_if_occupied()
            return
    if get_occupied_seat_count() >= _seats.size():
        return
    card.select_passenger()


func _unseat_last_occupied() -> void:
    for i in range(_seats.size() - 1, -1, -1):
        if _seats[i].remove_if_occupied():
            return


func _seat_passenger(passenger: Passenger, play_sound: bool = true) -> bool:
    for seat in _seats:
        if not seat.is_occupied():
            seat.assign_passenger(passenger, _get_hotkey_for_passenger(passenger))
            if play_sound:
                _play_click_sound()
            _update_seat_state()
            return true
    return false


func _on_card_selected(passenger: Passenger) -> void:
    var card := _cards_by_name.get(passenger.name) as PassengerCard
    var had_focus := card != null and card.get_seat_button() != null and card.get_seat_button().has_focus()
    if _seat_passenger(passenger, true):
        if card != null:
            card.hide()
        if _level != null:
            _level.add_passenger_to_player(passenger)
    _refresh_card_hotkeys_and_neighbors()
    _preview_seated_crew()
    var focus_owner := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
    var focus_invalid := (
        focus_owner == null
        or not focus_owner.is_visible_in_tree()
        or (focus_owner is BaseButton and (focus_owner as BaseButton).disabled)
    )
    if is_inside_tree() and (had_focus or focus_invalid):
        call_deferred("_focus_after_card_seated")


func _focus_after_card_seated() -> void:
    if get_occupied_seat_count() >= _seats.size() and _start_button != null and not _start_button.disabled:
        UiEffects.focus_silent(_start_button)
        return
    var visible_cards := get_visible_cards()
    if not visible_cards.is_empty():
        var btn := visible_cards[0].get_seat_button()
        if btn != null and not btn.disabled:
            UiEffects.focus_silent(btn)
            return
    if _start_button != null and not _start_button.disabled:
        UiEffects.focus_silent(_start_button)


func _on_seat_removed(passenger: Passenger, seat_name: String) -> void:
    var start_had_focus := _start_button != null and _start_button.has_focus()
    _play_click_sound()
    var card := _cards_by_name.get(passenger.name) as PassengerCard
    if card != null:
        card.show()
    if _level != null:
        _level.remove_passenger_from_player(passenger, seat_name)
    _update_seat_state()
    _refresh_card_hotkeys_and_neighbors()
    _preview_seated_crew()
    var focus_lost := is_inside_tree() and get_viewport().gui_get_focus_owner() == null
    if get_occupied_seat_count() == 0 and (start_had_focus or focus_lost):
        focus_default_control()


func _update_seat_state() -> void:
    var occupied_count := get_occupied_seat_count()
    _start_button.disabled = (occupied_count == 0)
    if occupied_count >= _seats.size():
        all_seats_filled.emit()
    else:
        seats_available.emit()


func _refresh_card_hotkeys_and_neighbors() -> void:
    for i in range(_ordered_cards.size()):
        if is_instance_valid(_ordered_cards[i]):
            _ordered_cards[i].set_hotkey_index(i + 1 if i < 9 else 0)
    for seat in _seats:
        if seat.is_occupied() and is_instance_valid(seat.assigned_passenger):
            seat.set_hotkey_index(_get_hotkey_for_passenger(seat.assigned_passenger))

    var visible_cards := get_visible_cards()

    var seat_btns: Array[Control] = []
    for s in _seats:
        var sb := s.get_remove_button()
        if sb != null:
            seat_btns.append(sb)

    var card_btns: Array[Control] = []
    for c in visible_cards:
        var cb := c.get_seat_button()
        if cb != null and not cb.disabled:
            card_btns.append(cb)

    var bottom_target: Control = _start_button if (_start_button != null and not _start_button.disabled) else _back_button
    var top_target: Control = seat_btns[0] if not seat_btns.is_empty() else bottom_target
    var mid_target: Control = card_btns[0] if not card_btns.is_empty() else bottom_target

    for i in range(seat_btns.size()):
        var sb := seat_btns[i]
        sb.focus_neighbor_left = sb.get_path_to(seat_btns[(i - 1 + seat_btns.size()) % seat_btns.size()])
        sb.focus_neighbor_right = sb.get_path_to(seat_btns[(i + 1) % seat_btns.size()])
        sb.focus_neighbor_bottom = sb.get_path_to(mid_target)
        sb.focus_neighbor_top = sb.get_path_to(bottom_target)

    for i in range(card_btns.size()):
        var cb := card_btns[i]
        cb.focus_neighbor_left = cb.get_path_to(card_btns[(i - 1 + card_btns.size()) % card_btns.size()])
        cb.focus_neighbor_right = cb.get_path_to(card_btns[(i + 1) % card_btns.size()])
        cb.focus_neighbor_top = cb.get_path_to(seat_btns[mini(i, seat_btns.size() - 1)] if not seat_btns.is_empty() else bottom_target)
        cb.focus_neighbor_bottom = cb.get_path_to(bottom_target)

    if _back_button != null:
        _back_button.focus_neighbor_top = _back_button.get_path_to(mid_target if not card_btns.is_empty() else top_target)
        _back_button.focus_neighbor_bottom = _back_button.get_path_to(top_target)
        if _start_button != null and not _start_button.disabled:
            _back_button.focus_neighbor_right = _back_button.get_path_to(_start_button)
            _back_button.focus_neighbor_left = _back_button.get_path_to(_start_button)
        else:
            _back_button.focus_neighbor_right = NodePath("")
            _back_button.focus_neighbor_left = NodePath("")

    if _start_button != null:
        _start_button.focus_neighbor_top = _start_button.get_path_to(mid_target if not card_btns.is_empty() else top_target)
        _start_button.focus_neighbor_bottom = _start_button.get_path_to(top_target)
        if _back_button != null:
            _start_button.focus_neighbor_left = _start_button.get_path_to(_back_button)
            _start_button.focus_neighbor_right = _start_button.get_path_to(_back_button)


func _on_start_level_pressed() -> void:
    if get_occupied_seat_count() == 0:
        return
    level_started.emit()


func _on_back_to_main_pressed() -> void:
    get_node("/root/Main").return_to_main_menu()
