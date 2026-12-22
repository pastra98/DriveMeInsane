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

var _opened_msec: int = 0
var _opened_frame: int = -1
var _hid_hud_controls_banner: bool = false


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


func _get_hud_controls_banner() -> CanvasItem:
    var parent := get_parent()
    if parent == null:
        return null
    var banner := parent.get_node_or_null("ControlsBanner") as CanvasItem
    if banner == _controls_banner:
        return null
    return banner


func open_pause() -> void:
    _opened_msec = Time.get_ticks_msec()
    _opened_frame = Engine.get_frames_drawn()
    var hud_banner := _get_hud_controls_banner()
    if hud_banner != null and hud_banner.visible:
        _hid_hud_controls_banner = true
        hud_banner.hide()
    show()
    _refresh_music_label(MusicPlayer.is_muted)
    if _controls_banner != null:
        _controls_banner.show_pinned()
    if is_inside_tree():
        get_tree().paused = true
    MusicPlayer.set_paused_ducking(true)
    UiEffects.focus_silent(_resume_button)


func close_pause() -> void:
    if is_inside_tree():
        var vp := get_viewport()
        if vp != null:
            var focus_owner := vp.gui_get_focus_owner()
            if focus_owner != null and (focus_owner == self or is_ancestor_of(focus_owner)):
                focus_owner.release_focus()
    hide()
    if _hid_hud_controls_banner:
        _hid_hud_controls_banner = false
        var hud_banner := _get_hud_controls_banner()
        if hud_banner != null:
            hud_banner.show()
    if is_inside_tree():
        get_tree().paused = false
    MusicPlayer.set_paused_ducking(false)


func _is_pause_event(event: InputEvent) -> bool:
    if event == null or not event.is_pressed() or event.is_echo():
        return false
    if event is InputEventWithModifiers:
        var mod_event := event as InputEventWithModifiers
        if mod_event.ctrl_pressed or mod_event.alt_pressed or mod_event.meta_pressed:
            return false
    if event.is_action_pressed("ui_pause", false, true):
        return true
    if event is InputEventKey:
        var key_event := event as InputEventKey
        for code in [key_event.keycode, key_event.physical_keycode, key_event.key_label]:
            if code == KEY_ESCAPE or code == KEY_P or code == KEY_PAUSE:
                return true
    return false


func _is_guarded_pause_input(event: InputEvent) -> bool:
    if event == null or not event.is_pressed():
        return false
    if (
        event.is_action("ui_accept")
        or event.is_action("ui_down")
        or event.is_action("ui_up")
        or event.is_action("drive_accelerate")
        or event.is_action("drive_brake")
        or event.is_action("drive_handbrake")
    ):
        return true
    if event is InputEventKey:
        var key_event := event as InputEventKey
        for code in [key_event.keycode, key_event.physical_keycode, key_event.key_label]:
            if code == KEY_SPACE or code == KEY_S or code == KEY_W or code == KEY_DOWN or code == KEY_UP:
                return true
    return false


func _input(event: InputEvent) -> void:
    if not visible or not is_inside_tree():
        return
    if _is_pause_event(event):
        get_viewport().set_input_as_handled()
        MusicPlayer.play_button_click()
        _on_resume_button_pressed()
        return
    var in_open_grace := _opened_frame >= 0 and (
        Engine.get_frames_drawn() <= _opened_frame + 1
        or (Time.get_ticks_msec() - _opened_msec) < 180
    )
    if _is_guarded_pause_input(event) and (in_open_grace or event.is_echo()):
        get_viewport().set_input_as_handled()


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
