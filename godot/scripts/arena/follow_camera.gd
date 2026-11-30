extends Camera3D

@export var target_path: NodePath
@export var follow_offset := Vector3(0.0, 8.5, 10.5)
@export var look_height := 1.0
@export var follow_smoothing := 7.0

var target: Node3D

func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	current = true

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var desired := target.global_position + follow_offset
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * delta))
	look_at(target.global_position + Vector3.UP * look_height, Vector3.UP)
