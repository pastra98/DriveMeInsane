extends TextureButton

const MUTED_TEXTURE := preload("res://gui/main_menu/muted.png")
const UNMUTED_TEXTURE := preload("res://gui/main_menu/unmuted.png")


func _ready() -> void:
    _refresh_textures(MusicPlayer.is_muted)
    if not MusicPlayer.mute_changed.is_connected(_refresh_textures):
        MusicPlayer.mute_changed.connect(_refresh_textures)
    UiEffects.attach_button(self, true)


func _on_pressed() -> void:
    MusicPlayer.toggle_mute()


func _unhandled_input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    var credits := get_node_or_null("../CreditsDialog") as AcceptDialog
    if credits != null and credits.visible:
        return
    if event is InputEventKey:
        var key_event := event as InputEventKey
        if key_event.pressed and not key_event.echo and key_event.keycode == KEY_M:
            MusicPlayer.toggle_mute()
            MusicPlayer.play_button_click()
            get_viewport().set_input_as_handled()


func _refresh_textures(is_muted: bool) -> void:
    if is_muted:
        texture_normal = MUTED_TEXTURE
        texture_hover = MUTED_TEXTURE
        texture_pressed = MUTED_TEXTURE
        tooltip_text = "Unmute Music [M]"
    else:
        texture_normal = UNMUTED_TEXTURE
        texture_hover = UNMUTED_TEXTURE
        texture_pressed = UNMUTED_TEXTURE
        tooltip_text = "Mute Music [M]"
