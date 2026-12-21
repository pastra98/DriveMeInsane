class_name AngerPreview
extends PanelContainer

const PIXEL_FONT: FontFile = preload("res://gui/fonts/Pixellari.ttf")
const SPEEDO_TEXTURE: Texture2D = preload("res://gui/game_hud/speedometer/speedo.png")
const MAX_SPEED_KPH: float = 80.0
const MIN_NEEDLE_ANGLE: float = deg_to_rad(-85.0)
const MAX_NEEDLE_ANGLE: float = deg_to_rad(85.0)

var _passengers: Array[Passenger] = []
var _header_text: String = "Select a passenger"
var _portrait_cache: Dictionary = {}

@onready var _header_label: Label = $VBox/HeaderLabel
@onready var _dial: Control = $VBox/Body/SpeedDial
@onready var _badges_box: VBoxContainer = $VBox/Body/Badges


func _ready() -> void:
    _apply_panel_style()
    if _dial != null and not _dial.draw.is_connected(_on_dial_draw):
        _dial.draw.connect(_on_dial_draw)
    _refresh_ui()


func _apply_panel_style() -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.11, 0.13, 0.18, 0.92)
    sb.border_width_left = 2
    sb.border_width_top = 2
    sb.border_width_right = 2
    sb.border_width_bottom = 2
    sb.border_color = Color(0.45, 0.52, 0.65, 0.9)
    sb.corner_radius_top_left = 6
    sb.corner_radius_top_right = 6
    sb.corner_radius_bottom_right = 6
    sb.corner_radius_bottom_left = 6
    sb.content_margin_left = 6.0
    sb.content_margin_right = 6.0
    sb.content_margin_top = 4.0
    sb.content_margin_bottom = 4.0
    add_theme_stylebox_override("panel", sb)


func preview_passengers(passengers: Array[Passenger], title_override: String = "") -> void:
    _passengers.clear()
    for p in passengers:
        if is_instance_valid(p):
            _passengers.append(p)
            var portrait_path := p.get_portrait_path("happy")
            if not _portrait_cache.has(portrait_path):
                _portrait_cache[portrait_path] = load(portrait_path)

    if not title_override.is_empty():
        _header_text = title_override
    elif _passengers.size() == 1:
        var p := _passengers[0]
        _header_text = "%s (+%d pt%s)" % [p.name, p.rage_points, "" if p.rage_points == 1 else "s"]
    elif _passengers.size() > 1:
        _header_text = "Car Setup (%d/3)" % _passengers.size()
    else:
        _header_text = "Select a passenger"

    _refresh_ui()


func _refresh_ui() -> void:
    if _header_label != null:
        _header_label.text = _header_text
    if _badges_box != null:
        _rebuild_badges()
    if _dial != null:
        _dial.queue_redraw()


func _speed_to_canvas_angle(kph: float) -> float:
    var t := clampf(kph / MAX_SPEED_KPH, 0.0, 1.0)
    return lerpf(MIN_NEEDLE_ANGLE, MAX_NEEDLE_ANGLE, t) - PI * 0.5


func _on_dial_draw() -> void:
    if _dial == null:
        return
    var speedo_pos := Vector2(8.0, 12.0)
    _dial.draw_texture(SPEEDO_TEXTURE, speedo_pos)
    var pivot := speedo_pos + Vector2(64.0, 117.0)

    var pins: Array[Dictionary] = []
    for p in _passengers:
        if not is_instance_valid(p):
            continue
        for eff in p.effects:
            if eff is TooFastEffect:
                var tf := eff as TooFastEffect
                var a_start := _speed_to_canvas_angle(tf.speed_threshold_kph)
                var a_end := _speed_to_canvas_angle(MAX_SPEED_KPH)
                _dial.draw_arc(pivot, 51.0, a_start, a_end, 24, Color(1.0, 0.30, 0.22, 0.65), 7.0, true)
                _draw_tick(pivot, a_start, 38.0, 62.0, Color(1.0, 0.45, 0.32, 0.95), 2.0)
                pins.append({
                    "passenger": p,
                    "kph": tf.speed_threshold_kph,
                    "color": Color(1.0, 0.35, 0.25, 1.0),
                    "tag": ">%d" % int(roundf(tf.speed_threshold_kph)),
                })
            elif eff is TooSlowEffect:
                var ts := eff as TooSlowEffect
                var a_start := _speed_to_canvas_angle(0.0)
                var a_end := _speed_to_canvas_angle(ts.speed_threshold_kph)
                _dial.draw_arc(pivot, 51.0, a_start, a_end, 20, Color(0.25, 0.72, 1.0, 0.65), 7.0, true)
                _draw_tick(pivot, a_end, 38.0, 62.0, Color(0.42, 0.84, 1.0, 0.95), 2.0)
                pins.append({
                    "passenger": p,
                    "kph": ts.speed_threshold_kph,
                    "color": Color(0.30, 0.78, 1.0, 1.0),
                    "tag": "<%d" % int(roundf(ts.speed_threshold_kph)),
                })
            elif eff is TooCloseEffect:
                var tc := eff as TooCloseEffect
                var a_start := _speed_to_canvas_angle(tc.speed_threshold_kph)
                var a_end := _speed_to_canvas_angle(MAX_SPEED_KPH)
                _dial.draw_arc(pivot, 59.0, a_start, a_end, 24, Color(1.0, 0.78, 0.16, 0.70), 4.0, true)
                _draw_tick(pivot, a_start, 44.0, 63.0, Color(1.0, 0.84, 0.25, 0.95), 2.0)
                pins.append({
                    "passenger": p,
                    "kph": tc.speed_threshold_kph,
                    "color": Color(1.0, 0.80, 0.18, 1.0),
                    "tag": "W>%d" % int(roundf(tc.speed_threshold_kph)),
                })

    # Group pins near the same speed threshold so shared thresholds (e.g. 40 kph) stagger cleanly.
    pins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return float(a["kph"]) < float(b["kph"])
    )
    var groups: Array[Array] = []
    for pin in pins:
        if groups.is_empty() or absf(float(groups[-1][0]["kph"]) - float(pin["kph"])) > 4.0:
            groups.append([pin])
        else:
            groups[-1].append(pin)

    for grp in groups:
        var count := grp.size()
        for idx in range(count):
            var pin: Dictionary = grp[idx]
            var slot := float(idx) - float(count - 1) * 0.5
            var base_angle := _speed_to_canvas_angle(float(pin["kph"]))
            var angle := base_angle + slot * deg_to_rad(8.0)
            var radius := 62.0 + float(idx % 2) * 16.0
            var center := pivot + Vector2(cos(angle), sin(angle)) * radius
            center.x = clampf(center.x, 12.0, _dial.size.x - 12.0)
            center.y = clampf(center.y, 12.0, _dial.size.y - 12.0)
            _draw_pin(center, pin["passenger"] as Passenger, pin["color"] as Color, str(pin["tag"]))


func _draw_tick(pivot: Vector2, angle: float, r_in: float, r_out: float, color: Color, width: float) -> void:
    var dir := Vector2(cos(angle), sin(angle))
    _dial.draw_line(pivot + dir * r_in, pivot + dir * r_out, color, width, true)


func _draw_pin(center: Vector2, passenger: Passenger, color: Color, tag: String) -> void:
    var box_size := 18.0
    var rect := Rect2(center - Vector2(box_size * 0.5, box_size * 0.5), Vector2(box_size, box_size))
    _dial.draw_rect(rect.grow(2.0), Color(0.08, 0.09, 0.12, 0.95), true)
    _dial.draw_rect(rect.grow(2.0), color, false, 2.0)
    var portrait_path := passenger.get_portrait_path("happy")
    var tex := _portrait_cache.get(portrait_path) as Texture2D
    if tex != null:
        _dial.draw_texture_rect(tex, rect, false)
    if PIXEL_FONT != null and not tag.is_empty():
        _dial.draw_string(PIXEL_FONT, center + Vector2(-11.0, 18.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 11, color)


func _rebuild_badges() -> void:
    for child in _badges_box.get_children():
        _badges_box.remove_child(child)
        child.queue_free()

    var entries: Array[Dictionary] = []
    var seen_keys: Dictionary = {}
    for p in _passengers:
        if not is_instance_valid(p):
            continue
        for eff in p.effects:
            var item := _describe_effect_badge(eff)
            if item.is_empty():
                continue
            var key: String = item["key"]
            if seen_keys.has(key):
                continue
            seen_keys[key] = true
            entries.append(item)

    if entries.is_empty():
        if _passengers.is_empty():
            entries.append({"text": "Focus a card", "bg": Color(0.22, 0.25, 0.32, 0.85), "fg": Color(0.82, 0.86, 0.92)})
        else:
            entries.append({"text": "Ready!", "bg": Color(0.18, 0.38, 0.24, 0.9), "fg": Color(0.75, 1.0, 0.78)})

    var max_badges := mini(entries.size(), 6)
    for i in range(max_badges):
        var entry: Dictionary = entries[i]
        _badges_box.add_child(_make_badge_pill(str(entry["text"]), entry["bg"] as Color, entry["fg"] as Color))


func _describe_effect_badge(eff: PassengerEffect) -> Dictionary:
    if eff is TooFastEffect:
        var tf := eff as TooFastEffect
        return {
            "key": "fast_%d" % int(roundf(tf.speed_threshold_kph)),
            "text": "FAST >%d kph" % int(roundf(tf.speed_threshold_kph)),
            "bg": Color(0.55, 0.16, 0.14, 0.92),
            "fg": Color(1.0, 0.86, 0.82),
        }
    if eff is TooSlowEffect:
        var ts := eff as TooSlowEffect
        return {
            "key": "slow_%d" % int(roundf(ts.speed_threshold_kph)),
            "text": "SLOW <%d kph" % int(roundf(ts.speed_threshold_kph)),
            "bg": Color(0.13, 0.35, 0.56, 0.92),
            "fg": Color(0.82, 0.94, 1.0),
        }
    if eff is TooCloseEffect:
        var tc := eff as TooCloseEffect
        return {
            "key": "close_%d" % int(roundf(tc.speed_threshold_kph)),
            "text": "WALL >%d kph" % int(roundf(tc.speed_threshold_kph)),
            "bg": Color(0.55, 0.38, 0.08, 0.92),
            "fg": Color(1.0, 0.92, 0.68),
        }
    if eff is DriftHaterEffect:
        return {
            "key": "drift",
            "text": "DRIFT [Space]",
            "bg": Color(0.62, 0.25, 0.10, 0.92),
            "fg": Color(1.0, 0.88, 0.72),
        }
    if eff is HatesRedEffect:
        return {
            "key": "red",
            "text": "RED / SIGNS",
            "bg": Color(0.60, 0.12, 0.20, 0.92),
            "fg": Color(1.0, 0.82, 0.86),
        }
    if eff is RelaxationFartEffect:
        var rf := eff as RelaxationFartEffect
        return {
            "key": "fart",
            "text": "FART +%d" % int(roundf(rf.insanity_delta)),
            "bg": Color(0.20, 0.44, 0.16, 0.92),
            "fg": Color(0.84, 1.0, 0.78),
        }
    if eff is InsanityScreamEffect:
        var isc := eff as InsanityScreamEffect
        return {
            "key": "scream",
            "text": "SCREAM +%d" % int(roundf(isc.insanity_delta)),
            "bg": Color(0.48, 0.15, 0.48, 0.92),
            "fg": Color(1.0, 0.82, 1.0),
        }
    if eff is ThrottleLockEffect:
        var tl := eff as ThrottleLockEffect
        return {
            "key": "lock_%d" % int(roundf(tl.required_insanity)),
            "text": "NO BRAKE @%d%%" % int(roundf(tl.required_insanity)),
            "bg": Color(0.55, 0.20, 0.08, 0.95),
            "fg": Color(1.0, 0.92, 0.42),
        }
    if eff is AutomaticEffect:
        var ae := eff as AutomaticEffect
        var sign_str := "+" if ae.insanity_delta > 0.0 else ""
        return {
            "key": "auto_%s" % str(ae.insanity_delta),
            "text": "CALM %s%d/s" % [sign_str, int(roundf(ae.insanity_delta))],
            "bg": Color(0.14, 0.40, 0.42, 0.92),
            "fg": Color(0.78, 0.98, 1.0),
        }
    return {}


func _make_badge_pill(text: String, bg: Color, fg: Color) -> PanelContainer:
    var pill := PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_width_left = 1
    sb.border_width_top = 1
    sb.border_width_right = 1
    sb.border_width_bottom = 1
    sb.border_color = fg.darkened(0.25)
    sb.corner_radius_top_left = 4
    sb.corner_radius_top_right = 4
    sb.corner_radius_bottom_right = 4
    sb.corner_radius_bottom_left = 4
    sb.content_margin_left = 5.0
    sb.content_margin_right = 5.0
    sb.content_margin_top = 1.0
    sb.content_margin_bottom = 1.0
    pill.add_theme_stylebox_override("panel", sb)

    var lbl := Label.new()
    lbl.text = text
    lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl.add_theme_font_override("font", PIXEL_FONT)
    lbl.add_theme_font_size_override("font_size", 12)
    lbl.add_theme_color_override("font_color", fg)
    pill.add_child(lbl)
    return pill
