extends MarginContainer


func setup(level_info: Dictionary) -> void:
    $Panel/VBoxContainer/LvlName.text %= level_info["level_number"]
    $Panel/VBoxContainer/TimeSec.text %= level_info["time"]
    $Panel/VBoxContainer/For1Star/Label.text %= level_info["1star"]
    $Panel/VBoxContainer/For2Star/Label.text %= level_info["2star"]
    $Panel/VBoxContainer/For3Star/Label.text %= level_info["3star"]
    $Panel/VBoxContainer/PrevPoints.text %= level_info["prev_points"]
