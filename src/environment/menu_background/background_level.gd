extends Node

const TIME_TO_TRAVERSE = 120

func _ready():
	run_tween()


func run_tween():
	var tween = create_tween().set_loops()
	tween.tween_property(
		$Path2D/PathFollow2D, "progress_ratio",
		1.0, TIME_TO_TRAVERSE
	).from(0.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
