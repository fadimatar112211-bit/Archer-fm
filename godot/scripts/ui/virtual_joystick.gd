extends Control

signal vector_changed(value: Vector2)

@export var deadzone_radius := 8.0
@export var touch_padding := 56.0

var _touch_index := -1
var _mouse_dragging := false
var _vector := Vector2.ZERO
var _knob_offset := Vector2.ZERO
var _travel_radius := 105.0

func _ready() -> void:
	custom_minimum_size = Vector2(300, 300)
	size = Vector2(300, 300)
	_travel_radius = minf(size.x, size.y) * 0.35
	# Input is tracked at the viewport level so Android touch IDs and drags
	# remain reliable even when the finger leaves the visible joystick disc.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(true)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			var local_point := _event_local_position(touch)
			if _touch_rect().has_point(local_point):
				_touch_index = touch.index
				_update_from_position(local_point)
				get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			_touch_index = -1
			_set_vector(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_from_position(_event_local_position(drag))
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and _touch_index == -1 and not _mouse_dragging:
			var local_point := _event_local_position(mouse)
			if _touch_rect().has_point(local_point):
				_mouse_dragging = true
				_touch_index = 0
				_update_from_position(local_point)
				get_viewport().set_input_as_handled()
		elif not mouse.pressed and _mouse_dragging:
			_mouse_dragging = false
			_touch_index = -1
			_set_vector(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_dragging and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_update_from_position(_event_local_position(event))
		get_viewport().set_input_as_handled()

func _touch_rect() -> Rect2:
	return Rect2(Vector2(-touch_padding, -touch_padding), size + Vector2.ONE * touch_padding * 2.0)

func _event_local_position(event: InputEvent) -> Vector2:
	# ScreenTouch/ScreenDrag positions are viewport coordinates, not Control-local.
	# Transform explicitly; make_input_local only handles mouse events consistently.
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse:
		return get_global_transform_with_canvas().affine_inverse() * event.position
	return Vector2.ZERO

func _update_from_position(point: Vector2) -> void:
	var center := size * 0.5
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
	draw_circle(center, _travel_radius + 30.0, Color(0.025, 0.045, 0.055, 0.54))
	draw_arc(center, _travel_radius + 26.0, 0.0, TAU, 64, Color(0.56, 0.76, 0.72, 0.78), 3.0, true)
	draw_circle(center, _travel_radius + 10.0, Color(0.16, 0.24, 0.25, 0.46))
	draw_arc(center, _travel_radius + 8.0, 0.0, TAU, 64, Color(0.82, 0.91, 0.86, 0.22), 1.5, true)
	draw_circle(center + _knob_offset, 48.0, Color(0.74, 0.89, 0.83, 0.96))
	draw_arc(center + _knob_offset, 42.0, 0.0, TAU, 48, Color(0.96, 1.0, 0.94, 0.95), 2.5, true)
	draw_circle(center + _knob_offset, 32.0, Color(0.26, 0.48, 0.40, 0.96))
