extends CanvasLayer

@export var player_path: NodePath = NodePath("../RangerPlayer")
@onready var player: CharacterBody3D = get_node_or_null(player_path)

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
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var info_panel := Panel.new()
	info_panel.position = Vector2(18, 14)
	info_panel.size = Vector2(302, 132)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.045, 0.05, 0.76)
	panel_style.corner_radius_top_left = 14
	panel_style.corner_radius_top_right = 14
	panel_style.corner_radius_bottom_left = 14
	panel_style.corner_radius_bottom_right = 14
	panel_style.border_width_left = 1
	panel_style.border_width_top = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1
	panel_style.border_color = Color(0.58, 0.72, 0.62, 0.55)
	info_panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(info_panel)

	var title := Label.new()
	title.text = "ماتار  |  رينجر"
	title.position = Vector2(32, 22)
	title.size = Vector2(270, 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	title.add_theme_font_size_override("font_size", 24)
	root.add_child(title)

	level_label = Label.new()
	level_label.position = Vector2(32, 57)
	level_label.size = Vector2(300, 28)
	level_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	level_label.add_theme_font_size_override("font_size", 18)
	root.add_child(level_label)

	health_label = Label.new()
	health_label.position = Vector2(32, 88)
	health_label.size = Vector2(300, 26)
	health_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	health_label.text = "الصحة"
	root.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(32, 116)
	health_bar.size = Vector2(270, 16)
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color(0.18, 0.72, 0.34)
	health_fill.corner_radius_top_left = 5
	health_fill.corner_radius_top_right = 5
	health_fill.corner_radius_bottom_left = 5
	health_fill.corner_radius_bottom_right = 5
	health_bar.add_theme_stylebox_override("fill", health_fill)
	var health_bg := StyleBoxFlat.new()
	health_bg.bg_color = Color(0.08, 0.12, 0.11)
	health_bg.corner_radius_top_left = 5
	health_bg.corner_radius_top_right = 5
	health_bg.corner_radius_bottom_left = 5
	health_bg.corner_radius_bottom_right = 5
	health_bar.add_theme_stylebox_override("background", health_bg)
	health_bar.show_percentage = false
	root.add_child(health_bar)

	combo_label = Label.new()
	combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_label.position = Vector2(-110, 16)
	combo_label.size = Vector2(220, 38)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	combo_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.03, 0.95))
	combo_label.add_theme_constant_override("shadow_offset_x", 2)
	combo_label.add_theme_constant_override("shadow_offset_y", 2)
	combo_label.add_theme_font_size_override("font_size", 19)
	combo_label.text = "الكومبو ٠ من ٥"
	root.add_child(combo_label)

	var joystick := Control.new()
	joystick.set_script(load("res://scripts/ui/virtual_joystick.gd"))
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(24, -170)
	joystick.custom_minimum_size = Vector2(148, 148)
	joystick.size = Vector2(148, 148)
	joystick.connect("vector_changed", _on_joystick_changed)
	root.add_child(joystick)

	var attack := _make_button(root, "هجوم", Vector2(-148, -112), Vector2(118, 72), Control.PRESET_BOTTOM_RIGHT)
	attack.add_theme_font_size_override("font_size", 24)
	attack.pressed.connect(_on_attack_pressed)
	var dodge := _make_button(root, "مراوغة", Vector2(-278, -76), Vector2(112, 62), Control.PRESET_BOTTOM_RIGHT)
	dodge.pressed.connect(_on_dodge_pressed)

	# Compact 2x2 Ultimate cluster keeps the combat controls readable on landscape phones.
	var ultimate_positions := [
		Vector2(-286, -292), Vector2(-148, -292),
		Vector2(-286, -242), Vector2(-148, -242)
	]
	for slot in range(4):
		var button := _make_button(root, "قدرة %d" % (slot + 1), ultimate_positions[slot], Vector2(132, 42), Control.PRESET_BOTTOM_RIGHT)
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_ultimate_pressed.bind(slot))
		ultimate_buttons.append(button)

func _make_button(parent: Control, caption: String, offset: Vector2, dimensions: Vector2, preset: Control.LayoutPreset) -> Button:
	var button := Button.new()
	button.text = caption
	button.set_anchors_preset(preset)
	button.position = offset
	button.size = dimensions
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	button.add_theme_color_override("font_disabled_color", Color(0.78, 0.79, 0.75, 0.88))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.09, 0.095, 0.84)
	normal.border_color = Color(0.62, 0.72, 0.58, 0.72)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color(0.10, 0.12, 0.12, 0.72)
	disabled.border_color = Color(0.38, 0.42, 0.39, 0.55)
	disabled.set_border_width_all(1)
	disabled.set_corner_radius_all(10)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", normal)
	button.add_theme_stylebox_override("disabled", disabled)
	parent.add_child(button)
	return button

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
			ultimate_buttons[i].text = "مقفلة %s" % _arabic_number(levels[i])
		elif seconds_left > 0:
			ultimate_buttons[i].text = "%s (%s ث)" % [names[i], _arabic_number(seconds_left)]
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
