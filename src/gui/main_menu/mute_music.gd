extends TextureButton

const MUTED_TEXTURE := preload("res://gui/main_menu/muted.png")
const UNMUTED_TEXTURE := preload("res://gui/main_menu/unmuted.png")


func _ready() -> void:
    _refresh_textures(MusicPlayer.is_muted)


func _on_button_down() -> void:
    var is_muted: bool = MusicPlayer.toggle_mute()
    _refresh_textures(is_muted)


func _refresh_textures(is_muted: bool) -> void:
    if is_muted:
        texture_normal = MUTED_TEXTURE
        texture_hover = UNMUTED_TEXTURE
        texture_pressed = UNMUTED_TEXTURE
    else:
        texture_normal = UNMUTED_TEXTURE
        texture_hover = MUTED_TEXTURE
        texture_pressed = MUTED_TEXTURE
