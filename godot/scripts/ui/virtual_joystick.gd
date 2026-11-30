extends Control

signal vector_changed(value: Vector2)

@export var deadzone_radius := 10.0
var _touch_index := -1
var _vector := Vector2.ZERO
var _knob_offset := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_from_position(_to_local_position(event.position))
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_set_vector(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_from_position(_to_local_position(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_index = 0
			_update_from_position(_to_local_position(event.position))
		else:
			_touch_index = -1
			_set_vector(Vector2.ZERO)
	elif event is InputEventMouseMotion and _touch_index == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_from_position(_to_local_position(event.position))

func _to_local_position(viewport_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_position

func _update_from_position(point: Vector2) -> void:
	var center := size * 0.5
	var offset := (point - center).limit_length(50.0)
	_knob_offset = offset
	var value := offset / 50.0
	if offset.length() < deadzone_radius:
		value = Vector2.ZERO
	_set_vector(value)
	queue_redraw()

func _set_vector(value: Vector2) -> void:
	_vector = value.limit_length(1.0)
	vector_changed.emit(_vector)
	if _vector == Vector2.ZERO:
		_knob_offset = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 62.0, Color(0.04, 0.07, 0.09, 0.38))
	draw_arc(center, 62.0, 0.0, TAU, 48, Color(0.68, 0.82, 0.88, 0.62), 2.5)
	draw_circle(center + _knob_offset, 23.0, Color(0.72, 0.88, 0.96, 0.82))
