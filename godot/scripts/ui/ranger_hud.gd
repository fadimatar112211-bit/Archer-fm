extends CanvasLayer

@export var player_path: NodePath = NodePath("../RangerPlayer")
@onready var player: CharacterBody3D = get_node_or_null(player_path)

var root_control: Control
var joystick: Control
var attack_button: Button
var dodge_button: Button
var health_bar: ProgressBar
var health_label: Label
var combo_label: Label
var level_label: Label
var ultimate_buttons: Array[Button] = []
var ultimate_unlocked: Array[int] = []
var ultimate_cooldown_remaining := 0.0

func _ready() -> void:
	_build_ui()
	if player == null:
		player = get_node_or_null("../RangerPlayer")
	if player != null:
		player.health_changed.connect(_on_health_changed)
		player.combo_changed.connect(_on_combo_changed)
		player.level_changed.connect(_on_level_changed)
		player.ultimate_changed.connect(_on_ultimate_changed)
		player.ultimate_cooldown_changed.connect(_on_ultimate_cooldown_changed)
		_on_health_changed(player.health, player.max_health)
		_on_level_changed(player.hero_level, player.experience)
		_on_ultimate_changed(player.get_unlocked_ultimates(), -1)
		_on_ultimate_cooldown_changed(player.ultimate_cooldown)

func _build_ui() -> void:
	root_control = Control.new()
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	var info_panel := Panel.new()
	info_panel.position = Vector2(24, 22)
	info_panel.size = Vector2(320, 142)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.045, 0.05, 0.80)
	panel_style.set_corner_radius_all(16)
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(0.58, 0.78, 0.66, 0.72)
	info_panel.add_theme_stylebox_override("panel", panel_style)
	root_control.add_child(info_panel)

	var title := Label.new()
	title.text = "ماتار  |  رينجر"
	title.position = Vector2(42, 30)
	title.size = Vector2(280, 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	title.add_theme_font_size_override("font_size", 25)
	root_control.add_child(title)

	level_label = Label.new()
	level_label.position = Vector2(42, 67)
	level_label.size = Vector2(286, 28)
	level_label.add_theme_color_override("font_color", Color(0.91, 0.95, 0.91))
	level_label.add_theme_font_size_override("font_size", 18)
	root_control.add_child(level_label)

	health_label = Label.new()
	health_label.position = Vector2(42, 96)
	health_label.size = Vector2(286, 24)
	health_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	root_control.add_child(health_label)

	health_bar = ProgressBar.new()
	health_bar.position = Vector2(42, 126)
	health_bar.size = Vector2(280, 12)
	health_bar.show_percentage = false
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color(0.20, 0.78, 0.40)
	health_fill.set_corner_radius_all(6)
	health_bar.add_theme_stylebox_override("fill", health_fill)
	var health_bg := StyleBoxFlat.new()
	health_bg.bg_color = Color(0.08, 0.12, 0.11)
	health_bg.set_corner_radius_all(6)
	health_bar.add_theme_stylebox_override("background", health_bg)
	root_control.add_child(health_bar)

	combo_label = Label.new()
	combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_label.position = Vector2(-150, 22)
	combo_label.size = Vector2(300, 42)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	combo_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.03, 0.95))
	combo_label.add_theme_constant_override("shadow_offset_x", 2)
	combo_label.add_theme_constant_override("shadow_offset_y", 2)
	combo_label.add_theme_font_size_override("font_size", 22)
	combo_label.text = "الكومبو ٠ من ٥"
	root_control.add_child(combo_label)

	joystick = Control.new()
	joystick.set_script(load("res://scripts/ui/virtual_joystick.gd"))
	joystick.custom_minimum_size = Vector2(228, 228)
	joystick.size = Vector2(228, 228)
	joystick.connect("vector_changed", _on_joystick_changed)
	root_control.add_child(joystick)

	attack_button = _make_button("هجوم", Vector2(160, 90), 25)
	attack_button.pressed.connect(_on_attack_pressed)
	dodge_button = _make_button("مراوغة", Vector2(160, 78), 21)
	dodge_button.pressed.connect(_on_dodge_pressed)

	var ultimate_names := ["السهم الخارق", "وابل الصواعق", "قنّاص الظلال", "عاصفة السهام"]
	for slot in range(4):
		var button := _make_button(ultimate_names[slot], Vector2(160, 58), 15)
		button.pressed.connect(_on_ultimate_pressed.bind(slot))
		ultimate_buttons.append(button)

	root_control.resized.connect(_layout_controls)
	_layout_controls()
	call_deferred("_layout_controls")

func _make_button(caption: String, dimensions: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = dimensions
	button.size = dimensions
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	button.add_theme_color_override("font_disabled_color", Color(0.78, 0.79, 0.75, 0.92))
	button.clip_text = true
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.045, 0.105, 0.095, 0.94)
	normal.border_color = Color(0.66, 0.82, 0.66, 0.88)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(15)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.12, 0.25, 0.19, 0.98)
	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color(0.075, 0.09, 0.085, 0.84)
	disabled.border_color = Color(0.38, 0.44, 0.39, 0.58)
	disabled.set_border_width_all(2)
	disabled.set_corner_radius_all(15)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	root_control.add_child(button)
	return button

func _layout_controls() -> void:
	if root_control == null or joystick == null or attack_button == null or dodge_button == null:
		return
	var viewport_size := root_control.size
	var safe_margin := 42.0
	joystick.position = Vector2(safe_margin, viewport_size.y - safe_margin - joystick.size.y)
	var right_x := viewport_size.x - safe_margin - attack_button.size.x
	var bottom_y := viewport_size.y - safe_margin - attack_button.size.y
	attack_button.position = Vector2(right_x, bottom_y)
	dodge_button.position = Vector2(right_x - dodge_button.size.x - 16.0, viewport_size.y - safe_margin - dodge_button.size.y)
	var top_row_y := bottom_y - 68.0
	var second_row_y := top_row_y - 66.0
	ultimate_buttons[0].position = Vector2(right_x - 176.0, second_row_y)
	ultimate_buttons[1].position = Vector2(right_x, second_row_y)
	ultimate_buttons[2].position = Vector2(right_x - 176.0, top_row_y)
	ultimate_buttons[3].position = Vector2(right_x, top_row_y)

func _arabic_number(value: int) -> String:
	var result := str(value)
	var western := "0123456789"
	var eastern := "٠١٢٣٤٥٦٧٨٩"
	for index in range(10):
		result = result.replace(western.substr(index, 1), eastern.substr(index, 1))
	return result

func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "الصحة: %s من %s" % [_arabic_number(roundi(current)), _arabic_number(roundi(maximum))]

func _on_combo_changed(count: int) -> void:
	combo_label.text = "الكومبو %s من ٥" % _arabic_number(count)

func _on_level_changed(level: int, experience: int) -> void:
	level_label.text = "المستوى %s   |   الخبرة %s" % [_arabic_number(level), _arabic_number(experience)]

func _on_ultimate_changed(unlocked: Array[int], _active_slot: int) -> void:
	ultimate_unlocked = unlocked.duplicate()
	_refresh_ultimate_buttons()

func _on_ultimate_cooldown_changed(remaining: float) -> void:
	ultimate_cooldown_remaining = remaining
	_refresh_ultimate_buttons()

func _refresh_ultimate_buttons() -> void:
	var names := ["السهم الخارق", "وابل الصواعق", "قنّاص الظلال", "عاصفة السهام"]
	var levels := [1, 10, 20, 30]
	var seconds_left := ceili(ultimate_cooldown_remaining)
	for i in range(ultimate_buttons.size()):
		var is_unlocked := ultimate_unlocked.has(i)
		ultimate_buttons[i].disabled = not is_unlocked or seconds_left > 0
		if not is_unlocked:
			ultimate_buttons[i].text = "%s  |  مستوى %s" % [names[i], _arabic_number(levels[i])]
		elif seconds_left > 0:
			ultimate_buttons[i].text = "%s  (%s ث)" % [names[i], _arabic_number(seconds_left)]
		else:
			ultimate_buttons[i].text = names[i]

func _on_joystick_changed(value: Vector2) -> void:
	if player != null:
		player.set_joystick(value)

func _on_attack_pressed() -> void:
	if player != null:
		player.perform_attack()

func _on_dodge_pressed() -> void:
	if player != null:
		player.perform_dodge()

func _on_ultimate_pressed(slot: int) -> void:
	if player != null:
		player.cast_ultimate(slot)
