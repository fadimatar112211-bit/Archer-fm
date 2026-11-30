extends Camera3D

# MATAR - smooth top-down Archero-style follow camera.
# The offset gives a 55-degree view: atan(14 / 10) ~= 54.5 degrees.
@export var target_path: NodePath
@export var follow_offset: Vector3 = Vector3(0.0, 14.0, 10.0)
@export_range(0.2, 3.0, 0.05) var look_height: float = 1.05
@export_range(1.0, 20.0, 0.5) var follow_smoothing: float = 8.5
@export var use_interpolated_target: bool = true

var target: Node3D
var _camera_initialized: bool = false


func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	current = true

	if not is_instance_valid(target):
		push_warning("MATAR Camera: target_path does not point to a Node3D.")
		return

	# Place the camera correctly before the first rendered frame.
	_update_camera(0.0, true)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return

	_update_camera(delta, false)


func _update_camera(delta: float, snap_to_target: bool) -> void:
	var target_transform: Transform3D = target.global_transform
	if use_interpolated_target:
		target_transform = target.get_global_transform_interpolated()

	var target_position: Vector3 = target_transform.origin
	var desired_position: Vector3 = target_position + follow_offset
	var focus_position: Vector3 = target_position + Vector3.UP * look_height

	# Camera3D looks down its local -Z axis. Build the desired orientation
	# directly, then interpolate position and rotation together.
	var desired_basis: Basis = Basis.looking_at(
		focus_position - desired_position,
		Vector3.UP
	)
	var desired_transform := Transform3D(desired_basis, desired_position)

	if snap_to_target or not _camera_initialized:
		global_transform = desired_transform
		_camera_initialized = true
		return

	# Exponential smoothing is frame-rate independent and avoids the
	# inconsistent lerp speed caused by using delta * a fixed constant.
	var weight := 1.0 - exp(-follow_smoothing * maxf(delta, 0.0))
	global_transform = global_transform.interpolate_with(desired_transform, weight)
