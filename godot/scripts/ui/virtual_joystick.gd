extends Control

signal vector_changed(value: Vector2)

@export var deadzone_radius := 10.0
var _touch_index := -1
var _vector := Vector2.ZERO
var _knob_offset := Vector2.ZERO
var _travel_radius := 50.0

func _ready() -> void:
	custom_minimum_size = Vector2(148, 148)
	size = Vector2(148, 148)
	_travel_radius = minf(size.x, size.y) * 0.34
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_from_position(_event_local_position(event))
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_set_vector(Vector2.ZERO)
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_from_position(_event_local_position(event))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_touch_index = 0
			_update_from_position(_event_local_position(event))
		else:
			_touch_index = -1
			_set_vector(Vector2.ZERO)
	elif event is InputEventMouseMotion and _touch_index == 0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_from_position(_event_local_position(event))

func _event_local_position(event: InputEvent) -> Vector2:
	# Convert viewport-space touch/mouse coordinates into this Control's local space.
	var local_event := make_input_local(event)
	if local_event is InputEventMouse:
		return (local_event as InputEventMouse).position
	if local_event is InputEventScreenTouch:
		return (local_event as InputEventScreenTouch).position
	if local_event is InputEventScreenDrag:
		return (local_event as InputEventScreenDrag).position
	return Vector2.ZERO

func _update_from_position(point: Vector2) -> void:
	var center := size * 0.5
	# _gui_input positions are local to this Control; use its own center.
	var offset := (point - center).limit_length(_travel_radius)
	_knob_offset = offset
	var value := offset / maxf(_travel_radius, 1.0)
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
	draw_circle(center, _travel_radius + 12.0, Color(0.04, 0.07, 0.09, 0.38))
	draw_arc(center, _travel_radius + 12.0, 0.0, TAU, 48, Color(0.68, 0.82, 0.88, 0.62), 2.5)
	draw_circle(center + _knob_offset, 23.0, Color(0.72, 0.88, 0.96, 0.82))
