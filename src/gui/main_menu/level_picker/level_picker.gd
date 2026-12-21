extends MarginContainer

signal level_selected(level_number: int)

@onready var _main = get_node("/root/Main")
@onready var _button_list: VBoxContainer = $Panel/VBoxContainer/VBoxContainer


func _ready() -> void:
    var level_numbers: Array[int] = _main.get_available_level_numbers()
    var unlocked_buttons: Array[Button] = []

    for level_number in level_numbers:
        var level_button := Button.new()
        level_button.text = str(level_number)
        if level_number == 1 or _main.completed_levels.has(level_number - 1):
            level_button.icon = load("res://gui/main_menu/level_picker/unlocked.png")
            level_button.focus_mode = Control.FOCUS_ALL
            unlocked_buttons.append(level_button)
        else:
            level_button.icon = load("res://gui/main_menu/level_picker/locked.png")
            level_button.disabled = true
            level_button.focus_mode = Control.FOCUS_NONE
        level_button.pressed.connect(_on_level_button_pressed.bind(level_number))
        _button_list.add_child(level_button)
        if not level_button.disabled:
            UiEffects.attach_button(level_button, true)

    var latest_unlocked: Button = unlocked_buttons[-1] if not unlocked_buttons.is_empty() else null

    var mute_btn := get_node_or_null("../TextureButton") as Control
    var credits_btn := get_node_or_null("../CreditsButton") as Button
    var quit_btn := get_node_or_null("../QuitButton") as Button
    var credits_dialog := get_node_or_null("../CreditsDialog") as AcceptDialog

    if credits_btn != null:
        UiEffects.attach_button(credits_btn, true)
    if quit_btn != null:
        if OS.has_feature("web"):
            quit_btn.hide()
        else:
            UiEffects.attach_button(quit_btn, true)
    if credits_dialog != null:
        UiEffects.setup_accept_dialog(credits_dialog)
        credits_dialog.visibility_changed.connect(func() -> void:
            if not credits_dialog.visible and is_instance_valid(credits_btn):
                UiEffects.focus_silent(credits_btn)
        )

    var bottom_controls: Array[Control] = []
    if mute_btn != null and mute_btn.visible:
        bottom_controls.append(mute_btn)
    if credits_btn != null and credits_btn.visible:
        bottom_controls.append(credits_btn)
    if quit_btn != null and quit_btn.visible:
        bottom_controls.append(quit_btn)

    for i in range(bottom_controls.size()):
        var ctrl := bottom_controls[i]
        var prev_ctrl := bottom_controls[(i - 1 + bottom_controls.size()) % bottom_controls.size()]
        var next_ctrl := bottom_controls[(i + 1) % bottom_controls.size()]
        ctrl.focus_neighbor_left = ctrl.get_path_to(prev_ctrl)
        ctrl.focus_neighbor_right = ctrl.get_path_to(next_ctrl)
        if latest_unlocked != null:
            ctrl.focus_neighbor_top = ctrl.get_path_to(latest_unlocked)
            ctrl.focus_neighbor_bottom = ctrl.get_path_to(unlocked_buttons[0])

    for i in range(unlocked_buttons.size()):
        var btn := unlocked_buttons[i]
        var prev_btn := unlocked_buttons[(i - 1 + unlocked_buttons.size()) % unlocked_buttons.size()]
        var next_btn := unlocked_buttons[(i + 1) % unlocked_buttons.size()]
        btn.focus_neighbor_top = btn.get_path_to(prev_btn)
        btn.focus_neighbor_bottom = btn.get_path_to(next_btn)
        if mute_btn != null:
            btn.focus_neighbor_left = btn.get_path_to(mute_btn)
        if not bottom_controls.is_empty():
            btn.focus_neighbor_right = btn.get_path_to(bottom_controls[-1])

    if latest_unlocked != null:
        UiEffects.focus_silent(latest_unlocked)


func _on_level_button_pressed(level_number: int) -> void:
    level_selected.emit(level_number)
    queue_free()


func _on_credits_pressed() -> void:
    var credits_dialog := get_node_or_null("../CreditsDialog") as AcceptDialog
    if credits_dialog != null:
        credits_dialog.popup_centered()


func _on_quit_pressed() -> void:
    get_tree().quit()
