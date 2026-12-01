extends SceneTree

const PREVIEW_SCENE := "res://scenes/heroes/ranger_preview.tscn"
const OUTPUT_DIR := "res://reports/ranger_visual"

var _scene: Node3D
var _camera: Camera3D
var _ranger: Node3D
var _animation_player: AnimationPlayer
var _report: PackedStringArray = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load(PREVIEW_SCENE) as PackedScene
	if packed == null:
		_fail("Could not load Ranger preview scene.")
		return
	_scene = packed.instantiate() as Node3D
	if _scene == null:
		_fail("Ranger preview root is not Node3D.")
		return
	root.add_child(_scene)
	current_scene = _scene
	await process_frame
	await process_frame

	_ranger = _scene.get_node_or_null("Ranger/RangerModel") as Node3D
	_camera = _scene.get_node_or_null("Camera3D") as Camera3D
	if _ranger == null or _camera == null:
		_fail("Ranger model or studio camera is missing.")
		return
	_animation_player = _find_animation_player(_ranger)
	if _animation_player == null:
		_fail("No AnimationPlayer found inside the Ranger GLB.")
		return

	var skeleton := _find_skeleton(_ranger)
	if skeleton == null:
		_fail("No Skeleton3D found inside the Ranger GLB.")
		return
	var bounds := _collect_bounds(_ranger)
	_scene.visible = true
	var ranger_root := _scene.get_node_or_null("Ranger") as Node3D
	if ranger_root != null:
		ranger_root.visible = true
	_ranger.visible = true
	for mesh_node in _ranger.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		mesh_instance.visible = true
		mesh_instance.layers = 1
	if bounds.size.y < 0.1:
		_fail("Ranger model bounds are invalid.")
		return

	var clips := _animation_player.get_animation_list()
	var required_parts := [
		"Face_Head", "Eye_Iris_L", "Eye_Iris_R", "Hair_Cap", "Hair_Fringe",
		"Hood_Down", "Torso_Upper", "Pauldron_L_0", "Bow_Frame_0",
		"Bow_Glow_0", "Quiver"
	]
	for part_name in required_parts:
		if _ranger.find_child(part_name, true, false) == null:
			_fail("Required Ranger visual part is missing: " + part_name)
			return
	var face_mesh := _ranger.find_child("Face_Head", true, false) as MeshInstance3D
	var face_material := face_mesh.get_surface_override_material(0) as StandardMaterial3D if face_mesh != null else null
	if face_material == null or face_material.albedo_color.r < 0.7:
		_fail("Runtime Ranger face material was not applied.")
		return
	var left_eye := _ranger.find_child("Eye_Iris_L", true, false) as MeshInstance3D
	var left_eye_material := left_eye.get_surface_override_material(0) as StandardMaterial3D if left_eye != null else null
	if left_eye_material == null or left_eye_material.albedo_color.b <= left_eye_material.albedo_color.r:
		_fail("Runtime Ranger blue eye material was not applied.")
		return
	_report.append("required_face_hair_cloak_armor_bow_parts=PASS")
	_report.append("runtime_face_material=PASS")
	_report.append("runtime_blue_iris_material=PASS")
	_report.append("MATAR RANGER VISUAL CAPTURE")
	_report.append("bones=%d" % skeleton.get_bone_count())
	_report.append("mesh_count=%d" % _ranger.find_children("*", "MeshInstance3D", true, false).size())
	_report.append("bounds=%s" % str(bounds))
	_report.append("animation_count=%d" % clips.size())
	_report.append("animations=%s" % ", ".join(clips))

	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_path)
	if mkdir_error != OK:
		_fail("Could not create output folder: " + output_path)
		return

	var center := bounds.get_center()
	var height := bounds.size.y
	var focus := center + Vector3.UP * (height * 0.06)
	var distance := maxf(3.8, height * 2.3)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 40.0
	_camera.near = 0.03
	_camera.far = maxf(100.0, height * 20.0)
	_camera.cull_mask = 0xFFFFF
	# The imported GLB can contain camera metadata. Explicitly make the studio
	# camera the only active camera before each diagnostic capture.
	for camera_node in _scene.find_children("*", "Camera3D", true, false):
		(camera_node as Camera3D).current = false
	_camera.make_current()

	# Four fixed diagnostic views of the exact imported production GLB.
	var views := [
		{"name": "01_front", "offset": Vector3(0.0, height * 0.22, -distance), "target": focus},
		{"name": "02_three_quarter", "offset": Vector3(-distance * 0.62, height * 0.22, -distance * 0.78), "target": focus},
		{"name": "03_side", "offset": Vector3(-distance, height * 0.18, 0.0), "target": focus},
		{"name": "04_back", "offset": Vector3(0.0, height * 0.22, distance), "target": focus}
	]
	for view in views:
		_camera.global_position = center + view["offset"]
		_camera.look_at(view["target"], Vector3.UP)
		_camera.make_current()
		_scene.force_update_transform()
		_ranger.force_update_transform()
		await _settle_frames(5)
		if not await _save_capture(output_path, view["name"]):
			return

	# A face portrait is framed from the measured model bounds, not a guessed GLB scale.
	var face_focus := Vector3(center.x, bounds.position.y + height * 0.78, center.z)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 30.0
	_camera.global_position = face_focus + Vector3(0.0, height * 0.10, -height * 1.9)
	_camera.look_at(face_focus, Vector3.UP)
	_camera.make_current()
	_scene.force_update_transform()
	_ranger.force_update_transform()
	print("MATAR_RANGER_CAMERA: pos=", _camera.global_position, " target=", focus, " bounds=", bounds, " behind=", _camera.is_position_behind(center), " projected=", _camera.unproject_position(center))
	await _settle_frames(3)
	if not await _save_capture(output_path, "05_face_closeup"):
		return

	# Capture representative real imported animation clips from the same GLB.
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 36.0
	_camera.global_position = center + Vector3(-distance * 0.45, height * 0.34, -distance * 0.92)
	_camera.look_at(focus, Vector3.UP)
	_camera.make_current()
	for clip_key in ["idle", "run", "attack", "dodge"]:
		var clip_name := _find_clip(clips, clip_key)
		if clip_name.is_empty():
			_report.append("missing_clip_%s=true" % clip_key)
			continue
		_animation_player.play(clip_name)
		_animation_player.seek(0.35, true)
		await _settle_frames(8)
		if not await _save_capture(output_path, "pose_" + clip_key):
			return
		_report.append("captured_%s=%s" % [clip_key, clip_name])

	var report_file := FileAccess.open(OUTPUT_DIR.path_join("ranger_visual_report.txt"), FileAccess.WRITE)
	if report_file == null:
		_fail("Could not write visual capture report.")
		return
	for line in _report:
		report_file.store_line(line)
	report_file.close()
	print("MATAR_RANGER_STUDIO_CAPTURE: PASS")
	print("MATAR_RANGER_STUDIO_CAPTURE_DIR: ", output_path)
	quit(0)

func _save_capture(output_path: String, capture_name: String) -> bool:
	await RenderingServer.frame_post_draw
	var capture_viewport := _camera.get_viewport()
	if capture_viewport == null:
		_fail("Studio camera is not attached to a rendering viewport for " + capture_name)
		return false
	var viewport_image := capture_viewport.get_texture().get_image()
	if viewport_image == null or viewport_image.is_empty():
		_fail("Viewport image is empty for " + capture_name)
		return false
	var file_path := output_path.path_join(capture_name + ".png")
	var save_error := viewport_image.save_png(file_path)
	if save_error != OK:
		_fail("Could not save " + file_path + " error=" + str(save_error))
		return false
	_report.append("capture=%s" % capture_name)
	print("MATAR_RANGER_CAPTURE: ", file_path)
	return true

func _settle_frames(count: int) -> void:
	for frame in range(count):
		await process_frame

func _collect_bounds(node: Node3D) -> AABB:
	var combined := AABB()
	var found := false
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	for item in meshes:
		var mesh_instance := item as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var mesh_bounds := mesh_instance.global_transform * mesh_instance.get_aabb()
		if not found:
			combined = mesh_bounds
			found = true
		else:
			combined = combined.merge(mesh_bounds)
	return combined

func _find_clip(clips: PackedStringArray, key: String) -> String:
	for clip in clips:
		if String(clip).to_lower().contains(key):
			return String(clip)
	return ""

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _fail(message: String) -> void:
	push_error("MATAR_RANGER_STUDIO_CAPTURE_FAIL: " + message)
	quit(1)
