extends Node

const TRAVERSE_DURATION_SECONDS: float = 120.0


func _ready() -> void:
    var path_follow := get_node_or_null("Path2D/PathFollow2D")
    if path_follow != null:
        path_follow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

    _apply_mipmapped_layer_filters()
    _start_camera_loop()


func _apply_mipmapped_layer_filters() -> void:
    var roots: Array[Node] = [self]
    var map_node := get_node_or_null("Map")
    if map_node != null:
        roots.append(map_node)

    for root in roots:
        for layer_name in ["Structures", "Shrubs", "Details"]:
            var layer := root.get_node_or_null(layer_name)
            if layer is CanvasItem:
                (layer as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _start_camera_loop() -> void:
    var tween := create_tween().set_loops()
    tween.tween_property(
        $Path2D/PathFollow2D,
        "progress_ratio",
        1.0,
        TRAVERSE_DURATION_SECONDS
    ).from(0.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
