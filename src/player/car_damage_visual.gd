class_name CarDamageVisual
extends RefCounted

const MAT_EMPTY: int = 0
const MAT_BODY: int = 1
const MAT_GLASS: int = 2
const MAT_OUTLINE: int = 3
const MAT_BUMPER: int = 4
const MAT_TIRE: int = 5
const MAT_HEADLIGHT: int = 6
const MAT_TAILLIGHT: int = 7

const SCUFF_NONE: int = 0
const SCUFF_LIGHT: int = 1
const SCUFF_METAL: int = 2
const SCUFF_SOOT: int = 3
const SCUFF_CRACK_DARK: int = 4
const SCUFF_CRACK_GLINT: int = 5
const SCUFF_LIGHT_BROKEN: int = 6

const COLOR_OUTLINE := Color8(50, 60, 57, 255)
const COLOR_SCUFF_LIGHT := Color8(196, 200, 204, 255)
const COLOR_SCUFF_METAL := Color8(125, 132, 136, 255)
const COLOR_SCUFF_SOOT := Color8(66, 72, 74, 255)
const COLOR_CRACK_DARK := Color8(50, 60, 57, 255)
const COLOR_CRACK_GLINT := Color8(232, 246, 255, 255)
const COLOR_LIGHT_BROKEN := Color8(72, 78, 80, 255)

var _width: int = 0
var _height: int = 0
var _base_image: Image
var _working_image: Image
var _texture: ImageTexture

var _base_pixels: PackedColorArray
var _base_material: PackedByteArray
var _max_crumple: PackedFloat32Array
var _disp_x: PackedFloat32Array
var _disp_y: PackedFloat32Array
var _scuff: PackedByteArray

var _applied_stage: int = 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
    _rng.seed = 1337


func set_seed(seed_value: int) -> void:
    _rng.seed = seed_value


func setup(base_texture: Texture2D) -> ImageTexture:
    _base_image = base_texture.get_image().duplicate() as Image
    if _base_image.get_format() != Image.FORMAT_RGBA8:
        _base_image.convert(Image.FORMAT_RGBA8)

    _width = _base_image.get_width()
    _height = _base_image.get_height()
    _working_image = _base_image.duplicate() as Image
    _texture = ImageTexture.create_from_image(_working_image)

    var count := _width * _height
    _base_pixels.resize(count)
    _base_material.resize(count)
    _max_crumple.resize(count)
    _disp_x.resize(count)
    _disp_y.resize(count)
    _scuff.resize(count)

    for y in range(_height):
        for x in range(_width):
            var idx := y * _width + x
            var c := _base_image.get_pixel(x, y)
            _base_pixels[idx] = c
            _base_material[idx] = _classify_pixel(c)
            _max_crumple[idx] = _compute_max_crumple(x, y)
            _disp_x[idx] = 0.0
            _disp_y[idx] = 0.0
            _scuff[idx] = SCUFF_NONE

    _applied_stage = 0
    return _texture


func get_texture() -> ImageTexture:
    return _texture


func get_working_image() -> Image:
    return _working_image


func get_base_image() -> Image:
    return _base_image


static func world_to_sprite_pixel(sprite: Sprite2D, world_pos: Vector2) -> Vector2:
    var local_pt := sprite.to_local(world_pos)
    var tex_size := sprite.texture.get_size() if sprite.texture != null else Vector2(64.0, 128.0)
    return local_pt - sprite.offset + tex_size * 0.5


static func world_normal_to_sprite_inward(sprite: Sprite2D, world_normal: Vector2) -> Vector2:
    if world_normal.is_zero_approx():
        return Vector2.ZERO
    return world_normal.rotated(-sprite.global_rotation).normalized()


func _classify_pixel(c: Color) -> int:
    if c.a < 0.5:
        return MAT_EMPTY
    if c.r < 0.08 and c.g < 0.08 and c.b < 0.08:
        return MAT_TIRE
    if c.r > 0.1 and c.r < 0.3 and c.g > 0.1 and c.g < 0.3 and c.b > 0.1 and c.b < 0.3:
        return MAT_OUTLINE
    if c.r > 0.9 and c.g > 0.9 and c.b > 0.9:
        return MAT_BODY
    if c.b > 0.85 and c.g > 0.7 and c.r < 0.7:
        return MAT_GLASS
    if c.r > 0.9 and c.g > 0.85 and c.b < 0.7:
        return MAT_HEADLIGHT
    if c.r > 0.55 and c.g < 0.2 and c.b < 0.3:
        return MAT_TAILLIGHT
    if absf(c.r - c.g) < 0.05 and c.r > 0.55 and c.r < 0.85:
        return MAT_BUMPER
    return MAT_BODY


func _compute_max_crumple(x: int, y: int) -> float:
    if y >= 92:
        var t := clampf(float(y - 92) / float(maxi(1, _height - 3 - 92)), 0.0, 1.0)
        return lerpf(3.0, 7.0, t)
    if y <= 18:
        return 5.0
    if x <= 14 or x >= 49:
        return 4.0
    return 1.5


func apply_impact(pixel_pos: Vector2, inward_dir: Vector2, damage: float, health_ratio: float) -> void:
    if _base_image == null or damage <= 0.0:
        return

    var cx := clampf(pixel_pos.x, 4.0, float(_width - 4))
    var cy := clampf(pixel_pos.y, 10.0, float(_height - 4))
    var center := Vector2(cx, cy)

    var dir := inward_dir
    if dir.length_squared() < 0.001:
        dir = (Vector2(_width * 0.5, _height * 0.5) - center).normalized()
    else:
        dir = dir.normalized()
    var tangent := Vector2(-dir.y, dir.x)

    var t := clampf(damage / 42.0, 0.18, 1.0)
    var radius := lerpf(10.0, 24.0, t)
    var push_strength := lerpf(1.5, 5.5, t)

    _deform_region(center, dir, tangent, radius, push_strength, damage)

    if damage >= 12.0 and cy >= 82.0:
        var crack_origin := Vector2(clampf(cx, 12.0, 52.0), 84.0)
        var crack_count := 2 if damage < 24.0 else 4
        _stamp_glass_cracks(crack_origin, crack_count, lerpf(6.0, 14.0, t))
    elif damage >= 10.0 and _has_glass_nearby(center, radius * 0.9):
        var nearest_glass := _find_nearest_glass(center, int(ceilf(radius)))
        if nearest_glass.x >= 0:
            _stamp_glass_cracks(nearest_glass, 2, lerpf(5.0, 10.0, t))

    apply_health_stage(health_ratio, false)
    _rebuild_texture()


func _deform_region(
    center: Vector2,
    dir: Vector2,
    tangent: Vector2,
    radius: float,
    push_strength: float,
    damage: float
) -> void:
    var min_x := maxi(0, int(floorf(center.x - radius)))
    var max_x := mini(_width - 1, int(ceilf(center.x + radius)))
    var min_y := maxi(0, int(floorf(center.y - radius)))
    var max_y := mini(_height - 1, int(ceilf(center.y + radius)))

    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            var offset := Vector2(float(x) - center.x, float(y) - center.y)
            var dist := offset.length()
            if dist >= radius:
                continue

            var w := clampf(1.0 - dist / radius, 0.0, 1.0)
            var w2 := w * w
            var idx := y * _width + x

            var max_c := _max_crumple[idx]
            var dx := _disp_x[idx] + dir.x * (push_strength * w2)
            var dy := _disp_y[idx] + dir.y * (push_strength * w2)
            var d_len := sqrt(dx * dx + dy * dy)
            if d_len > max_c and d_len > 0.0001:
                var scale := max_c / d_len
                dx *= scale
                dy *= scale
            _disp_x[idx] = dx
            _disp_y[idx] = dy

            var mat := _base_material[idx]
            if mat == MAT_BODY or mat == MAT_BUMPER:
                var proj_n := offset.dot(dir)
                var proj_t := offset.dot(tangent)
                var streak_hash := _pixel_hash(int(roundf(proj_t * 0.7)), int(roundf(proj_n * 0.35)))
                if w > 0.68 and damage >= 14.0 and streak_hash < 0.72:
                    _upgrade_scuff(idx, SCUFF_SOOT)
                elif w > 0.48 and streak_hash < 0.58:
                    _upgrade_scuff(idx, SCUFF_METAL)
                elif w > 0.25 and streak_hash < 0.42:
                    _upgrade_scuff(idx, SCUFF_LIGHT)
            elif (mat == MAT_HEADLIGHT or mat == MAT_TAILLIGHT) and w > 0.22 and damage >= 6.0:
                _scuff[idx] = SCUFF_LIGHT_BROKEN


func _upgrade_scuff(idx: int, new_level: int) -> void:
    var current := _scuff[idx]
    if current == SCUFF_CRACK_DARK or current == SCUFF_CRACK_GLINT or current == SCUFF_LIGHT_BROKEN:
        return
    if new_level > current:
        _scuff[idx] = new_level


func _pixel_hash(a: int, b: int) -> float:
    var n := (a * 374761393 + b * 668265263) ^ 0x5bd1e995
    n = ((n >> 13) ^ n) * 1274126177
    n = (n >> 16) ^ n
    return float(n & 0x7fff) / 32767.0


func _has_glass_nearby(center: Vector2, radius: float) -> bool:
    var min_x := maxi(0, int(floorf(center.x - radius)))
    var max_x := mini(_width - 1, int(ceilf(center.x + radius)))
    var min_y := maxi(0, int(floorf(center.y - radius)))
    var max_y := mini(_height - 1, int(ceilf(center.y + radius)))
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            if _base_material[y * _width + x] == MAT_GLASS:
                if Vector2(float(x) - center.x, float(y) - center.y).length() <= radius:
                    return true
    return false


func _find_nearest_glass(center: Vector2, radius: int) -> Vector2:
    var best := Vector2(-1.0, -1.0)
    var best_d2 := INF
    var min_x := maxi(0, int(center.x) - radius)
    var max_x := mini(_width - 1, int(center.x) + radius)
    var min_y := maxi(0, int(center.y) - radius)
    var max_y := mini(_height - 1, int(center.y) + radius)
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            if _base_material[y * _width + x] == MAT_GLASS:
                var d2 := Vector2(float(x) - center.x, float(y) - center.y).length_squared()
                if d2 < best_d2:
                    best_d2 = d2
                    best = Vector2(float(x), float(y))
    return best


func _stamp_glass_cracks(origin: Vector2, count: int, max_len: float) -> void:
    var angle_offset := _rng.randf_range(0.32, 0.78)
    for i in range(count):
        var base_angle := angle_offset + (TAU * float(i) / float(maxi(1, count))) + _rng.randf_range(-0.42, 0.42)
        var seg_len := max_len * _rng.randf_range(0.6, 1.0)
        var p0 := origin
        var mid := p0 + Vector2.from_angle(base_angle) * (seg_len * 0.48)
        var p1 := mid + Vector2.from_angle(base_angle + _rng.randf_range(-0.7, 0.7)) * (seg_len * 0.52)
        _draw_crack_line(p0, mid)
        _draw_crack_line(mid, p1)
        if seg_len > 9.0 and i % 2 == 0:
            var fork_angle := base_angle + (_rng.randf_range(0.55, 1.05) * (1.0 if i % 4 == 0 else -1.0))
            _draw_crack_line(mid, mid + Vector2.from_angle(fork_angle) * (seg_len * 0.35))


func _draw_crack_line(a: Vector2, b: Vector2) -> void:
    var x0 := int(roundf(a.x))
    var y0 := int(roundf(a.y))
    var x1 := int(roundf(b.x))
    var y1 := int(roundf(b.y))
    var dx := absi(x1 - x0)
    var sx := 1 if x0 < x1 else -1
    var dy := -absi(y1 - y0)
    var sy := 1 if y0 < y1 else -1
    var err := dx + dy

    var step_i := 0
    while true:
        if x0 >= 0 and x0 < _width and y0 >= 0 and y0 < _height:
            var idx := y0 * _width + x0
            if _base_material[idx] == MAT_GLASS:
                _scuff[idx] = SCUFF_CRACK_DARK
                if step_i % 3 == 1 and x0 + 1 < _width:
                    var g_idx := y0 * _width + (x0 + 1)
                    if _base_material[g_idx] == MAT_GLASS and _scuff[g_idx] == SCUFF_NONE:
                        _scuff[g_idx] = SCUFF_CRACK_GLINT
        if x0 == x1 and y0 == y1:
            break
        var e2 := 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy
        step_i += 1


func apply_health_stage(health_ratio: float, rebuild: bool = true) -> void:
    if _base_image == null:
        return

    var changed := false
    if health_ratio <= 0.65 and _applied_stage < 1:
        _applied_stage = 1
        _deform_region(Vector2(24.0, 114.0), Vector2(0.15, -1.0).normalized(), Vector2(1.0, 0.15).normalized(), 11.0, 1.5, 10.0)
        _deform_region(Vector2(44.0, 110.0), Vector2(-0.2, -1.0).normalized(), Vector2(1.0, -0.2).normalized(), 9.0, 1.2, 8.0)
        changed = true

    if health_ratio <= 0.35 and _applied_stage < 2:
        _applied_stage = 2
        _deform_region(Vector2(32.0, 108.0), Vector2(0.0, -1.0), Vector2(1.0, 0.0), 16.0, 2.5, 18.0)
        _stamp_glass_cracks(Vector2(20.0, 84.0), 3, 10.0)
        for y in range(95, 112):
            for x in range(22, 43):
                var idx := y * _width + x
                if _base_material[idx] == MAT_BODY and _pixel_hash(x, y) < 0.32:
                    _upgrade_scuff(idx, SCUFF_SOOT)
        changed = true

    if rebuild and changed:
        _rebuild_texture()


func apply_totaled_wreck() -> void:
    if _base_image == null:
        return

    apply_health_stage(0.0, false)
    _applied_stage = 3

    # Heavy crumpled front end and hood buckle
    _deform_region(Vector2(32.0, 118.0), Vector2(0.0, -1.0), Vector2(1.0, 0.0), 22.0, 4.8, 38.0)
    _deform_region(Vector2(18.0, 114.0), Vector2(0.35, -0.94), Vector2(0.94, 0.35), 14.0, 3.2, 26.0)
    _deform_region(Vector2(46.0, 114.0), Vector2(-0.35, -0.94), Vector2(0.94, -0.35), 14.0, 3.2, 26.0)

    # Shatter both headlights
    for y in range(104, 122):
        for x in range(4, 60):
            var idx := y * _width + x
            if _base_material[idx] == MAT_HEADLIGHT:
                _scuff[idx] = SCUFF_LIGHT_BROKEN

    # Heavy spiderweb cracks on windshield & side windows
    _stamp_glass_cracks(Vector2(22.0, 83.0), 5, 15.0)
    _stamp_glass_cracks(Vector2(41.0, 82.0), 4, 14.0)
    _stamp_glass_cracks(Vector2(10.0, 50.0), 3, 9.0)
    _stamp_glass_cracks(Vector2(53.0, 46.0), 3, 9.0)

    # Engine-bay soot / scorch spread across hood
    for y in range(90, 118):
        for x in range(14, 50):
            var idx := y * _width + x
            var mat := _base_material[idx]
            if mat == MAT_BODY or mat == MAT_BUMPER:
                var d := Vector2((float(x) - 32.0) / 18.0, (float(y) - 103.0) / 14.0).length()
                if d < 1.0:
                    var h := _pixel_hash(int(roundf((x + y * 0.35) * 0.7)), int(roundf(y * 0.4)))
                    if d < 0.55 and h < 0.8:
                        _upgrade_scuff(idx, SCUFF_SOOT)
                    elif d < 0.82 and h < 0.6:
                        _upgrade_scuff(idx, SCUFF_METAL)

    _rebuild_texture()


func _apply_scuff_color(base_color: Color, scuff_type: int) -> Color:
    match scuff_type:
        SCUFF_LIGHT:
            return base_color.lerp(COLOR_SCUFF_LIGHT, 0.72)
        SCUFF_METAL:
            return COLOR_SCUFF_METAL
        SCUFF_SOOT:
            return COLOR_SCUFF_SOOT
        SCUFF_CRACK_DARK:
            return COLOR_CRACK_DARK
        SCUFF_CRACK_GLINT:
            return COLOR_CRACK_GLINT
        SCUFF_LIGHT_BROKEN:
            return COLOR_LIGHT_BROKEN
        _:
            return base_color


func _rebuild_texture() -> void:
    var count := _width * _height
    var out_colors := PackedColorArray()
    out_colors.resize(count)
    var out_mat := PackedByteArray()
    out_mat.resize(count)

    # Pass A: Inverse-mapping resample so crumpled pixels never leave gaps
    for y in range(_height):
        for x in range(_width):
            var dst_idx := y * _width + x
            var sx := roundi(float(x) - _disp_x[dst_idx])
            var sy := roundi(float(y) - _disp_y[dst_idx])
            if sx >= 0 and sx < _width and sy >= 0 and sy < _height:
                var src_idx := sy * _width + sx
                var mat := _base_material[src_idx]
                if mat != MAT_EMPTY:
                    out_mat[dst_idx] = mat
                    out_colors[dst_idx] = _apply_scuff_color(_base_pixels[src_idx], _scuff[src_idx])
                    continue
            out_mat[dst_idx] = MAT_EMPTY
            out_colors[dst_idx] = Color(0.0, 0.0, 0.0, 0.0)

    # Pass B: Preserve crisp 1px dark outline around non-tire silhouette boundary
    for y in range(_height):
        for x in range(_width):
            var idx := y * _width + x
            var mat := out_mat[idx]
            if mat == MAT_EMPTY or mat == MAT_TIRE:
                continue
            var is_border := (
                x == 0 or y == 0 or x == _width - 1 or y == _height - 1
                or out_mat[idx - 1] == MAT_EMPTY
                or out_mat[idx + 1] == MAT_EMPTY
                or out_mat[idx - _width] == MAT_EMPTY
                or out_mat[idx + _width] == MAT_EMPTY
            )
            if is_border:
                _working_image.set_pixel(x, y, COLOR_OUTLINE)
            else:
                _working_image.set_pixel(x, y, out_colors[idx])

    # Clear transparent pixels explicitly
    for y in range(_height):
        for x in range(_width):
            var idx := y * _width + x
            if out_mat[idx] == MAT_EMPTY:
                _working_image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))

    _texture.update(_working_image)
