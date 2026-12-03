extends SceneTree

const PREVIEW_SCENE := "res://scenes/heroes/ranger_preview.tscn"
const OUTPUT_DIR := "res://reports/ranger_visual"

var _scene: Node3D
var _camera: Camera3D
var _ranger: Node3D
var _animation_player: AnimationPlayer
var _report: PackedStringArray = []
var _previous_pose_image: Image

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
	# The playable Ranger applies its material palette and model fitting in
	# _ready(). Do not fit it a second time here: the old duplicate fit shifted
	# the imported mesh below the studio floor while the loose pixel check passed.
	var ranger_player := _scene.get_node_or_null("Ranger")
	if ranger_player != null:
		ranger_player.call("_apply_ranger_material_palette")
	_scene.force_update_transform()
	_ranger.force_update_transform()
	await _settle_frames(2)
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
	if skeleton.get_bone_count() != 21:
		_fail("Original Ranger GLB should import 21 bones; found %d." % skeleton.get_bone_count())
		return
	if _ranger.find_children("*", "MeshInstance3D", true, false).is_empty():
		_fail("Original Ranger GLB contains no MeshInstance3D nodes.")
		return
	for required_clip in ["idle", "walk", "run", "attack", "dodge", "skill", "hit", "death"]:
		if _find_clip(clips, required_clip).is_empty():
			_fail("Original Ranger GLB is missing animation clip: " + required_clip)
			return
	_report.append("source_asset=original_27_97_MB_ranger_merged_animated.glb")
	_report.append("original_ranger_rig=21_bones")
	_report.append("all_eight_authored_clips=PASS")
	_report.append("MATAR RANGER VISUAL CAPTURE")
	_report.append("bones=%d" % skeleton.get_bone_count())
	_report.append("mesh_count=%d" % _ranger.find_children("*", "MeshInstance3D", true, false).size())
	_report.append("mesh_nodes=%s" % str(_collect_mesh_names(_ranger)))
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
	if center.y < -0.15 or center.y > height * 0.65:
		_fail("Ranger fitted bounds are outside the studio floor frame; center=%s bounds=%s" % [str(center), str(bounds)])
		return
	# Keep the preview scene's known-good camera framing. Reconstructing a
	# camera from the skinned mesh AABB produced a false floor-only view in CI.
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 38.0
	_camera.near = 0.03
	_camera.far = maxf(100.0, height * 20.0)
	_camera.cull_mask = 0xFFFFF
	_camera.set_cull_mask_value(1, true)
	for camera_node in _scene.find_children("*", "Camera3D", true, false):
		(camera_node as Camera3D).current = false
	_camera.global_position = Vector3(0.0, 2.1, 3.7)
	_camera.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	_camera.make_current()
	_scene.force_update_transform()
	_ranger.force_update_transform()
	var original_camera_transform := _camera.global_transform
	var original_camera_fov := _camera.fov
	await _settle_frames(5)
	print("MATAR_RANGER_FRONT_CAMERA: pos=", _camera.global_position, " bounds=", bounds, " model_visible=", _ranger.is_visible_in_tree(), " meshes=", _collect_mesh_debug(_ranger))
	if not await _save_capture(output_path, "01_front"):
		return

	# Move along the same proven front-facing view direction for a readable
	# face portrait instead of guessing the imported GLB's forward axis.
	var face_focus := Vector3(center.x, bounds.position.y + height * 0.78, center.z)
	_camera.global_position = Vector3(0.0, 2.2, 2.5)
	_camera.look_at(face_focus, Vector3.UP)
	_camera.fov = 30.0
	_camera.make_current()
	_scene.force_update_transform()
	_ranger.force_update_transform()
	print("MATAR_RANGER_CAMERA: pos=", _camera.global_position, " target=", face_focus, " bounds=", bounds, " behind=", _camera.is_position_behind(face_focus), " projected=", _camera.unproject_position(face_focus))
	await _settle_frames(3)
	if not await _save_capture(output_path, "05_face_closeup"):
		return

	# Restore the known-good preview framing for the imported animation poses.
	_camera.global_transform = original_camera_transform
	_camera.fov = original_camera_fov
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
	# Reject blank captures: the viewport must contain a visible amount of
	# non-background pixels, otherwise the camera framing is not accepted.
	var capture_bounds := _collect_bounds(_ranger)
	var validation_point := capture_bounds.get_center()
	if capture_name == "05_face_closeup":
		validation_point.y = capture_bounds.position.y + capture_bounds.size.y * 0.78
	var projected_model_center := _camera.unproject_position(validation_point)
	if projected_model_center.x < viewport_image.get_width() * 0.25 or projected_model_center.x > viewport_image.get_width() * 0.75 or projected_model_center.y < viewport_image.get_height() * 0.18 or projected_model_center.y > viewport_image.get_height() * 0.82:
		_fail("Ranger projected focus is outside the safe capture frame in " + capture_name + "; focus=" + str(projected_model_center))
		return false
	var character_color_pixels := 0
	for y in range(int(viewport_image.get_height() * 0.15), int(viewport_image.get_height() * 0.85), 3):
		for x in range(int(viewport_image.get_width() * 0.25), int(viewport_image.get_width() * 0.75), 3):
			var pixel := viewport_image.get_pixel(x, y)
			# Ranger's authored hair, skin and gold trim contain warm orange tones;
			# the dark studio background and green floor cannot satisfy this test.
			if pixel.r > pixel.g * 1.08 and pixel.r > pixel.b * 1.15 and pixel.r > 0.20:
				character_color_pixels += 1
	if character_color_pixels < 100:
		_fail("Ranger pixels are missing from " + capture_name + "; warm character samples=" + str(character_color_pixels))
		return false
	if capture_name.begins_with("pose_"):
		if _previous_pose_image != null and viewport_image.get_data() == _previous_pose_image.get_data():
			_fail("Animation pose capture did not visually change for " + capture_name)
			return false
		_previous_pose_image = viewport_image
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

func _collect_mesh_debug(node: Node) -> PackedStringArray:
	var details := PackedStringArray()
	for item in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := item as MeshInstance3D
		details.append("%s:visible=%s:layers=%d:mesh=%s:position=%s" % [
			mesh_instance.name,
			str(mesh_instance.is_visible_in_tree()),
			mesh_instance.layers,
			str(mesh_instance.mesh != null),
			str(mesh_instance.global_position)
		])
	return details

func _collect_mesh_names(node: Node) -> PackedStringArray:
	var names := PackedStringArray()
	for item in node.find_children("*", "MeshInstance3D", true, false):
		names.append(String(item.name))
	return names

func _collect_bounds(node: Node3D) -> AABB:
	# Build each mesh transform relative to the preview model from local
	# transforms. global_transform can be stale in a manually-instantiated
	# SceneTree capture immediately after the player applies its model fit.
	var combined := AABB()
	var found := false
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	for item in meshes:
		var mesh_instance := item as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative_transform := mesh_instance.transform
		var parent := mesh_instance.get_parent()
		while parent != null and parent != node:
			if parent is Node3D:
				relative_transform = (parent as Node3D).transform * relative_transform
			parent = parent.get_parent()
		var mesh_bounds := mesh_instance.get_aabb() * (node.transform * relative_transform)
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
