class_name PauseMenu
extends Control

signal resumed
signal restarted
signal main_menu_requested

@onready var _resume_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/ResumeButton
@onready var _restart_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/RestartButton
@onready var _music_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/MusicButton
@onready var _main_menu_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/MainMenuButton
@onready var _controls_banner: ControlsBanner = $ControlsBanner


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    UiEffects.install(self, true)
    _refresh_music_label(MusicPlayer.is_muted)
    if not MusicPlayer.mute_changed.is_connected(_refresh_music_label):
        MusicPlayer.mute_changed.connect(_refresh_music_label)

    var btns: Array[Button] = [_resume_button, _restart_button, _music_button, _main_menu_button]
    for i in range(btns.size()):
        var btn := btns[i]
        var prev_btn := btns[(i - 1 + btns.size()) % btns.size()]
        var next_btn := btns[(i + 1) % btns.size()]
        btn.focus_neighbor_top = btn.get_path_to(prev_btn)
        btn.focus_neighbor_bottom = btn.get_path_to(next_btn)


func open_pause() -> void:
    show()
    _refresh_music_label(MusicPlayer.is_muted)
    if _controls_banner != null:
        _controls_banner.show_pinned()
    if is_inside_tree():
        get_tree().paused = true
    MusicPlayer.set_paused_ducking(true)
    UiEffects.focus_silent(_resume_button)


func close_pause() -> void:
    hide()
    if is_inside_tree():
        get_tree().paused = false
    MusicPlayer.set_paused_ducking(false)


func _input(event: InputEvent) -> void:
    if not visible or not is_inside_tree():
        return
    if event.is_action_pressed("ui_pause") and not event.is_echo():
        get_viewport().set_input_as_handled()
        MusicPlayer.play_button_click()
        _on_resume_button_pressed()


func _refresh_music_label(is_muted: bool) -> void:
    if _music_button != null:
        _music_button.text = "Music: Off" if is_muted else "Music: On"


func _on_resume_button_pressed() -> void:
    close_pause()
    resumed.emit()


func _on_restart_button_pressed() -> void:
    close_pause()
    restarted.emit()
    var main := get_node_or_null("/root/Main")
    if main != null and main.current_level != null:
        main.current_level.restart_level()


func _on_music_button_pressed() -> void:
    MusicPlayer.toggle_mute()


func _on_main_menu_button_pressed() -> void:
    close_pause()
    main_menu_requested.emit()
    var main := get_node_or_null("/root/Main")
    if main != null:
        main.return_to_main_menu()
