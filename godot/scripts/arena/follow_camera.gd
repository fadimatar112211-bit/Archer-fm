extends Camera3D

@export var target_path: NodePath
@export var follow_offset := Vector3(0.0, 5.9, 7.1)
@export var look_height := 1.25
@export var follow_smoothing := 10.0

var target: Node3D
var _look_ahead := Vector3.ZERO

func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	current = true

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var planar_velocity := Vector3(target.velocity.x, 0.0, target.velocity.z) if target is CharacterBody3D else Vector3.ZERO
	var desired_look_ahead := planar_velocity.limit_length(5.0) * 0.16
	_look_ahead = _look_ahead.lerp(desired_look_ahead, 1.0 - exp(-5.0 * delta))
	var desired := target.global_position + follow_offset + _look_ahead * 0.28
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * delta))
	look_at(target.global_position + Vector3.UP * look_height + _look_ahead, Vector3.UP)
