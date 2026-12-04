extends DirectionalLight3D

@export var target_path: NodePath = NodePath("../RangerPlayer")
@export var follow_offset: Vector3 = Vector3.ZERO

var _target: Node3D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if not is_instance_valid(_target):
		push_warning("MATAR Light: target_path does not point to a Node3D.")
		return
	_sync_to_target()


func _process(_delta: float) -> void:
	if is_instance_valid(_target):
		_sync_to_target()


func _sync_to_target() -> void:
	global_position = _target.global_position + follow_offset
