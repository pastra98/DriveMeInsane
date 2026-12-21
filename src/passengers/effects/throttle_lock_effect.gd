class_name ThrottleLockEffect
extends PassengerEffect

var required_insanity: float = 0.0


func _init(insanity_threshold: float) -> void:
    required_insanity = insanity_threshold
    display_name = "All Gas, No Brakes"
    name = "ThrottleLock"


func _on_context_bound() -> void:
    if _passenger != null and not _passenger.insanity_changed.is_connected(_on_insanity_changed):
        _passenger.insanity_changed.connect(_on_insanity_changed)


func _on_insanity_changed(new_insanity: float, _delta: float, _reason: String) -> void:
    if is_instance_valid(_car):
        _car.set_throttle_lock(self, new_insanity >= required_insanity)


func _exit_tree() -> void:
    if is_instance_valid(_car):
        _car.set_throttle_lock(self, false)


func get_description() -> String:
    return "%s:\nIf the passenger reaches insanity level %s, they prevent you from slowing down or braking." % [
        display_name,
        _format_number(required_insanity),
    ]
