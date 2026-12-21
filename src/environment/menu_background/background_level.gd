extends Node

const TRAVERSE_DURATION_SECONDS: float = 120.0


func _ready() -> void:
    _start_camera_loop()


func _start_camera_loop() -> void:
    var tween := create_tween().set_loops()
    tween.tween_property(
        $Path2D/PathFollow2D,
        "progress_ratio",
        1.0,
        TRAVERSE_DURATION_SECONDS
    ).from(0.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
