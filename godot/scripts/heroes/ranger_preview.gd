extends Node3D

@onready var ranger: Node = $Ranger


func _ready() -> void:
	var animation_player := _find_animation_player(ranger)
	if animation_player == null:
		_fail("No AnimationPlayer was found in the imported Ranger GLB.")
		return

	var skeleton := _find_skeleton(ranger)
	if skeleton == null:
		_fail("No Skeleton3D was found in the imported Ranger GLB.")
		return

	var bone_count := skeleton.get_bone_count()
	if bone_count > 0:
		print("MATAR_RANGER_ROOT_BASELINE: pose_position=", skeleton.get_bone_pose_position(0),
			" pose_rotation=", skeleton.get_bone_pose_rotation(0),
			" pose_scale=", skeleton.get_bone_pose_scale(0),
			" rest=", skeleton.get_bone_rest(0),
			" global_pose=", skeleton.get_bone_global_pose(0))
	if bone_count != 21:
		_fail("The pinned original Ranger GLB should import a 21-bone rig; found %d." % bone_count)
		return

	var animation_names := animation_player.get_animation_list()
	if animation_names.size() < 8:
		_fail("Ranger should import all eight expected animations; found %d." % animation_names.size())
		return

	var required_animations := ["attack", "death", "dodge", "hit", "idle", "run", "skill", "walk"]
	for required in required_animations:
		var found_required := false
		for animation_name in animation_names:
			if String(animation_name).to_lower().contains(required):
				found_required = true
				break
		if not found_required:
			_fail("Ranger is missing the expected '%s' animation." % required)
			return

	var idle_animation := ""
	for animation_name in animation_names:
		if String(animation_name).to_lower().contains("idle"):
			idle_animation = String(animation_name)
			break

	if idle_animation.is_empty():
		_fail("No animation containing 'idle' was found in Ranger.")
		return

	animation_player.play(idle_animation)
	if not animation_player.is_playing():
		_fail("Ranger Idle animation did not start playing.")
		return

	var mesh_stats := {"mesh_count": 0}
	_collect_mesh_stats(ranger, mesh_stats)
	if int(mesh_stats["mesh_count"]) <= 0 or not mesh_stats.has("bounds"):
		_fail("Ranger GLB contains no renderable mesh instances.")
		return
	var model_bounds: AABB = mesh_stats["bounds"]
	if model_bounds.size.y <= 0.1:
		_fail("Ranger renderable model has an invalid height.")
		return

	var animation_list := ", ".join(animation_names)
	print("MATAR_RANGER_AUDIT: bones=", bone_count)
	print("MATAR_RANGER_AUDIT: animation_count=", animation_names.size())
	print("MATAR_RANGER_AUDIT: animations=", animation_list)
	print("MATAR_RANGER_AUDIT: idle=", idle_animation)
	print("MATAR_RANGER_AUDIT: playback=playing")
	print("MATAR_RANGER_AUDIT: mesh_count=", mesh_stats["mesh_count"])
	print("MATAR_RANGER_AUDIT: model_bounds=", model_bounds)
	print("MATAR_RANGER_AUDIT: model_height=", model_bounds.size.y)

	var report_dir := ProjectSettings.globalize_path("res://reports")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(report_dir)
	if mkdir_error != OK:
		_fail("Could not create Ranger audit report directory.")
		return

	var report := FileAccess.open("res://reports/ranger_audit.txt", FileAccess.WRITE)
	if report == null:
		_fail("Could not write Ranger audit report.")
		return

	report.store_line("MATAR Ranger Godot import audit")
	report.store_line("source_asset=original_27_97_MB_ranger_merged_animated.glb")
	report.store_line("bones=%d" % bone_count)
	report.store_line("animation_count=%d" % animation_names.size())
	report.store_line("animations=%s" % animation_list)
	report.store_line("idle=%s" % idle_animation)
	report.store_line("playback=playing")
	report.store_line("mesh_count=%d" % int(mesh_stats["mesh_count"]))
	report.store_line("model_bounds=%s" % str(model_bounds))
	report.store_line("model_height=%.4f" % model_bounds.size.y)
	report.close()

	# Capture the original model and its real imported animation clips from
	# this live scene. This is the proven viewport path used by the portrait;
	# a separate SceneTree camera was intermittently rendering only the floor.
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var preview_texture := get_viewport().get_texture()
		var preview_camera := get_viewport().get_camera_3d()
		if preview_texture == null or preview_camera == null:
			push_error("MATAR_RANGER_STUDIO_PREVIEW: viewport texture or active camera is missing.")
			return
		var output_dir := ProjectSettings.globalize_path("res://reports/ranger_visual")
		var capture_mkdir_error := DirAccess.make_dir_recursive_absolute(output_dir)
		if capture_mkdir_error != OK:
			push_error("MATAR_RANGER_STUDIO_PREVIEW: could not create output folder.")
			return
		var preview_image := preview_texture.get_image()
		var preview_path := ProjectSettings.globalize_path("user://ranger_character_preview.png")
		var save_error := preview_image.save_png(preview_path)
		if save_error != OK:
			push_error("MATAR_RANGER_STUDIO_PREVIEW: could not save portrait; error=%s" % save_error)
			return
		preview_image.save_png(output_dir.path_join("01_front.png"))
		print("MATAR_RANGER_STUDIO_PREVIEW: ", preview_path)
		var original_fov := preview_camera.fov
		preview_camera.fov = 30.0
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		preview_texture = get_viewport().get_texture()
		if preview_texture != null:
			preview_texture.get_image().save_png(output_dir.path_join("05_face_closeup.png"))
		preview_camera.fov = original_fov
		for clip_key in ["idle", "run", "attack", "dodge"]:
			var clip_name := ""
			for animation_name in animation_names:
				if String(animation_name).to_lower().contains(clip_key):
					clip_name = String(animation_name)
					break
			if clip_name.is_empty():
				push_error("MATAR_RANGER_STUDIO_PREVIEW: missing pose clip " + clip_key)
				return
			# Start each clip through the same AnimationPlayer path used by the
			# playable Ranger. Keep the imported skeleton pose intact: this GLB's
			# raw rest pose is offset below the visible model, so reset_bone_poses()
			# moves the entire skinned mesh below the floor. Animation tracks write
			# absolute bone poses; stopping and selecting the next clip is enough.
			animation_player.stop()
			var pose_animation := animation_player.get_animation(clip_name)
			for track_index in range(pose_animation.get_track_count()):
				print("MATAR_RANGER_ANIM_TRACK: clip=", clip_key, " path=", pose_animation.track_get_path(track_index), " type=", pose_animation.track_get_type(track_index), " keys=", pose_animation.track_get_key_count(track_index))
			animation_player.play(clip_name)
			var pose_time := 0.24
			if clip_key == "run":
				pose_time = 0.20
			elif clip_key == "attack":
				pose_time = 0.28
			elif clip_key == "dodge":
				pose_time = 0.20
			animation_player.seek(pose_time, true)
			animation_player.advance(0.0)
			for settle_frame in range(3):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var diagnostic_mesh := ranger.find_children("*", "MeshInstance3D", true, false)
			var diagnostic_mesh_node := diagnostic_mesh[0] as MeshInstance3D if not diagnostic_mesh.is_empty() else null
			print("MATAR_RANGER_ANIM_POSE: clip=", clip_key, " time=", pose_time,
				" model_global=", ranger.get_node("RangerModel").global_transform,
				" skeleton_local=", skeleton.transform, " skeleton_global=", skeleton.global_transform,
				" mesh_local=", diagnostic_mesh_node.transform if diagnostic_mesh_node != null else Transform3D.IDENTITY,
				" mesh_global=", diagnostic_mesh_node.global_transform if diagnostic_mesh_node != null else Transform3D.IDENTITY,
				" mesh_parent=", diagnostic_mesh_node.get_parent().get_path() if diagnostic_mesh_node != null else NodePath(),
				" mesh_top_level=", diagnostic_mesh_node.top_level if diagnostic_mesh_node != null else false,
				" root_pose_position=", skeleton.get_bone_pose_position(0),
				" root_pose_rotation=", skeleton.get_bone_pose_rotation(0),
				" root_global_pose=", skeleton.get_bone_global_pose(0))
			preview_texture = get_viewport().get_texture()
			if preview_texture == null:
				push_error("MATAR_RANGER_STUDIO_PREVIEW: no viewport texture for " + clip_key)
				return
			var pose_image := preview_texture.get_image()
			var pose_error := pose_image.save_png(output_dir.path_join("pose_" + clip_key + ".png"))
			if pose_error != OK:
				push_error("MATAR_RANGER_STUDIO_PREVIEW: could not save " + clip_key + " pose.")
				return
			print("MATAR_RANGER_STUDIO_POSE: ", clip_key, " -> ", clip_name)


func _collect_mesh_stats(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var world_bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
			if stats.has("bounds"):
				var previous_bounds: AABB = stats["bounds"]
				stats["bounds"] = previous_bounds.merge(world_bounds)
			else:
				stats["bounds"] = world_bounds
			stats["mesh_count"] = int(stats["mesh_count"]) + 1
	for child in node.get_children():
		_collect_mesh_stats(child, stats)


func _fail(message: String) -> void:
	push_error("MATAR_RANGER_AUDIT_FAILED: " + message)
	get_tree().quit(1)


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
