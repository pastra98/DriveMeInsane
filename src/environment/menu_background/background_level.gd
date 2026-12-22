extends Node

const TRAVERSE_DURATION_SECONDS: float = 120.0


func _ready() -> void:
    var path_follow := get_node_or_null("Path2D/PathFollow2D")
    if path_follow != null:
        path_follow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

    _apply_mipmapped_layer_filters()
    Level.ensure_world_backdrop(self)
    _apply_camera_bounds()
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


func _apply_camera_bounds() -> void:
    var cam := get_node_or_null("Path2D/PathFollow2D/Camera2D") as Camera2D
    if cam == null:
        return
    var structures := get_node_or_null("Structures") as TileMapLayer
    if structures == null:
        structures = get_node_or_null("Map/Structures") as TileMapLayer
    if structures == null:
        return
    var used_rect: Rect2i = structures.get_used_rect()
    if used_rect.size.x <= 0 or used_rect.size.y <= 0:
        return
    var tile_size: Vector2 = Vector2(structures.tile_set.tile_size) if structures.tile_set != null else Vector2(64.0, 64.0)
    var top_left: Vector2 = structures.to_global(Vector2(used_rect.position) * tile_size)
    var bottom_right: Vector2 = structures.to_global(Vector2(used_rect.position + used_rect.size) * tile_size)
    cam.limit_left = roundi(minf(top_left.x, bottom_right.x))
    cam.limit_top = roundi(minf(top_left.y, bottom_right.y))
    cam.limit_right = roundi(maxf(top_left.x, bottom_right.x))
    cam.limit_bottom = roundi(maxf(top_left.y, bottom_right.y))
    cam.limit_smoothed = false


func _start_camera_loop() -> void:
    var tween := create_tween().set_loops()
    tween.tween_property(
        $Path2D/PathFollow2D,
        "progress_ratio",
        1.0,
        TRAVERSE_DURATION_SECONDS
    ).from(0.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
