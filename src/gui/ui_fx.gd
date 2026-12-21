class_name UiEffects
extends RefCounted

const HOVER_SCALE := Vector2(1.04, 1.04)
const PRESS_SCALE := Vector2(0.96, 0.96)
const FOCUS_RING_COLOR := Color(1.0, 0.88, 0.25, 1.0)


static func install(root: Node, play_click_sfx: bool = true) -> void:
    if root == null or not is_instance_valid(root):
        return
    if root is BaseButton:
        attach_button(root as BaseButton, play_click_sfx)
    elif root is AcceptDialog:
        setup_accept_dialog(root as AcceptDialog)
    for child in root.get_children():
        install(child, play_click_sfx)


static func attach_button(button: BaseButton, play_click_sfx: bool = true) -> void:
    if button == null or not is_instance_valid(button):
        return
    if button.has_meta(&"_ui_fx_attached"):
        return
    button.set_meta(&"_ui_fx_attached", true)

    _update_pivot(button)
    button.call_deferred("set_pivot_offset", button.size * 0.5)
    button.resized.connect(_update_pivot.bind(button))

    if button is TextureButton:
        _ensure_texture_focus_ring(button as TextureButton)

    button.mouse_entered.connect(_on_mouse_entered.bind(button))
    button.mouse_exited.connect(_on_mouse_exited.bind(button))
    button.focus_entered.connect(_on_focus_entered.bind(button))
    button.focus_exited.connect(_on_focus_exited.bind(button))
    button.button_down.connect(_on_button_down.bind(button))
    button.button_up.connect(_on_button_up.bind(button))
    button.pressed.connect(_on_pressed.bind(button, play_click_sfx))


static func focus_silent(control: Control) -> void:
    if control == null or not is_instance_valid(control):
        return
    control.set_meta(&"_ui_fx_silent_focus", true)
    control.call_deferred("grab_focus")


static func setup_accept_dialog(dialog: AcceptDialog) -> void:
    if dialog == null or not is_instance_valid(dialog):
        return
    if dialog.has_meta(&"_ui_fx_dialog_setup"):
        return
    dialog.set_meta(&"_ui_fx_dialog_setup", true)

    var ok_button := dialog.get_ok_button()
    if ok_button != null:
        attach_button(ok_button, true)

    dialog.visibility_changed.connect(func() -> void:
        if is_instance_valid(dialog) and dialog.visible:
            var ok := dialog.get_ok_button()
            if ok != null:
                focus_silent(ok)
    )

    dialog.window_input.connect(func(event: InputEvent) -> void:
        if not is_instance_valid(dialog) or not dialog.visible:
            return
        if event is InputEventKey:
            var key_event := event as InputEventKey
            if not key_event.pressed or key_event.echo:
                return
            if (
                key_event.keycode == KEY_ESCAPE
                or key_event.keycode == KEY_ENTER
                or key_event.keycode == KEY_KP_ENTER
                or key_event.keycode == KEY_SPACE
                or key_event.is_action_pressed("ui_cancel")
                or key_event.is_action_pressed("ui_accept")
            ):
                var music := dialog.get_node_or_null("/root/MusicPlayer")
                if music != null and music.has_method("play_button_click"):
                    music.play_button_click()
                dialog.hide()
                var vp := dialog.get_viewport()
                if vp != null:
                    vp.set_input_as_handled()
    )


static func _update_pivot(button: BaseButton) -> void:
    if is_instance_valid(button):
        button.pivot_offset = button.size * 0.5


static func _ensure_texture_focus_ring(tex_button: TextureButton) -> void:
    var ring := tex_button.get_node_or_null("FocusRing") as ReferenceRect
    if ring == null:
        ring = ReferenceRect.new()
        ring.name = "FocusRing"
        ring.border_color = FOCUS_RING_COLOR
        ring.border_width = 3.0
        ring.editor_only = false
        ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
        ring.set_anchors_preset(Control.PRESET_FULL_RECT)
        ring.offset_left = -3.0
        ring.offset_top = -3.0
        ring.offset_right = 3.0
        ring.offset_bottom = 3.0
        tex_button.add_child(ring)
    ring.visible = tex_button.has_focus()


static func _tween_scale(button: BaseButton, target: Vector2, duration: float, trans: Tween.TransitionType = Tween.TRANS_BACK) -> void:
    if not is_instance_valid(button) or not button.is_inside_tree():
        return
    _update_pivot(button)
    if button.has_meta(&"_ui_fx_tween"):
        var prev: Variant = button.get_meta(&"_ui_fx_tween")
        if prev is Tween and (prev as Tween).is_valid():
            (prev as Tween).kill()
    var tween := button.create_tween()
    tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    tween.tween_property(button, "scale", target, duration).set_trans(trans).set_ease(Tween.EASE_OUT)
    button.set_meta(&"_ui_fx_tween", tween)


static func _play_hover_sfx(node: Node) -> void:
    if not is_instance_valid(node) or not node.is_inside_tree():
        return
    var music := node.get_node_or_null("/root/MusicPlayer")
    if music != null and music.has_method("play_button_hover"):
        music.play_button_hover()


static func _play_click_sfx(node: Node) -> void:
    if not is_instance_valid(node) or not node.is_inside_tree():
        return
    var music := node.get_node_or_null("/root/MusicPlayer")
    if music != null and music.has_method("play_button_click"):
        music.play_button_click()


static func _on_mouse_entered(button: BaseButton) -> void:
    if not is_instance_valid(button) or button.disabled:
        return
    _tween_scale(button, HOVER_SCALE, 0.08)
    _play_hover_sfx(button)


static func _on_mouse_exited(button: BaseButton) -> void:
    if not is_instance_valid(button):
        return
    if not button.has_focus():
        _tween_scale(button, Vector2.ONE, 0.08, Tween.TRANS_QUAD)


static func _on_focus_entered(button: BaseButton) -> void:
    if not is_instance_valid(button):
        return
    var ring := button.get_node_or_null("FocusRing") as CanvasItem
    if ring != null:
        ring.visible = true
    var silent := false
    if button.has_meta(&"_ui_fx_silent_focus"):
        silent = true
        button.remove_meta(&"_ui_fx_silent_focus")
    if not button.disabled:
        _tween_scale(button, HOVER_SCALE, 0.08)
        if not silent:
            _play_hover_sfx(button)


static func _on_focus_exited(button: BaseButton) -> void:
    if not is_instance_valid(button):
        return
    var ring := button.get_node_or_null("FocusRing") as CanvasItem
    if ring != null:
        ring.visible = false
    if not button.is_hovered():
        _tween_scale(button, Vector2.ONE, 0.08, Tween.TRANS_QUAD)


static func _on_button_down(button: BaseButton) -> void:
    if not is_instance_valid(button) or button.disabled:
        return
    _tween_scale(button, PRESS_SCALE, 0.05, Tween.TRANS_QUAD)


static func _on_button_up(button: BaseButton) -> void:
    if not is_instance_valid(button):
        return
    var target := HOVER_SCALE if (not button.disabled and (button.is_hovered() or button.has_focus())) else Vector2.ONE
    _tween_scale(button, target, 0.09)


static func _on_pressed(button: BaseButton, play_click_sfx: bool) -> void:
    if not is_instance_valid(button) or button.disabled:
        return
    if play_click_sfx:
        _play_click_sfx(button)
    var target := HOVER_SCALE if (button.is_hovered() or button.has_focus()) else Vector2.ONE
    _tween_scale(button, target, 0.11)
