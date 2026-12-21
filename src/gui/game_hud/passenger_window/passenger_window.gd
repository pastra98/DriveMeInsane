extends MarginContainer

@onready var _insanity_bar: TextureProgressBar = $VBoxContainer/InsanityBar
@onready var _effect_label: RichTextLabel = $VBoxContainer/CurrentEffect
@onready var _portrait: TextureRect = $VBoxContainer/PassengerPic
@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func update_insanity(new_value: float, delta: float, reason: String) -> void:
    _insanity_bar.value = new_value
    var is_increase := delta >= 0.0
    var text_color := "red" if is_increase else "deepskyblue"
    _effect_label.text = "[wave amp=51 freq=10][color=%s]%s" % [text_color, reason]
    _animation_player.stop()
    _animation_player.play("go_red_anim" if is_increase else "go_blue_anim")


func clear_text() -> void:
    _effect_label.text = ""


func update_picture(texture_path: String) -> void:
    _portrait.texture = load(texture_path)
