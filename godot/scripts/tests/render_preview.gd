extends SceneTree

func _initialize() -> void:
	call_deferred("_capture_preview")

func _capture_preview() -> void:
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	if packed == null:
		push_error("MATAR_RENDER_FAIL: main scene failed to load")
		quit(1)
		return
	var game := packed.instantiate()
	root.add_child(game)
	current_scene = game
	# Imported hero GLBs may contain camera metadata; explicitly bind the arena
	# follow camera so the capture always shows the actual playable world.
	var arena_camera := game.get_node_or_null("Camera3D") as Camera3D
	if arena_camera == null:
		push_error("MATAR_RENDER_FAIL: arena follow camera missing")
		quit(1)
		return
	arena_camera.current = true
	arena_camera.far = 300.0
	arena_camera.near = 0.05
	arena_camera.cull_mask = 0xFFFF
	arena_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	arena_camera.fov = 43.0
	var arena := game.get_node_or_null("Arena") as Node3D
	if arena == null:
		push_error("MATAR_RENDER_FAIL: arena node missing")
		quit(1)
		return
	print("MATAR_RENDER_DIAGNOSTIC: arena_children=", arena.get_child_count(), " camera=", arena_camera.global_position, " target=", arena_camera.target_path)
	for camera_node in game.find_children("*", "Camera3D", true, false):
		var candidate := camera_node as Camera3D
		candidate.current = candidate == arena_camera
		print("MATAR_RENDER_CAMERA: ", candidate.get_path(), " current=", candidate.current, " visible=", candidate.is_visible_in_tree())
	var ranger_model := game.get_node("RangerPlayer/RangerModel") as Node3D
	var model_meshes := ranger_model.find_children("*", "MeshInstance3D", true, false)
	var combined_bounds := AABB()
	var has_bounds := false
	for node in model_meshes:
		var mesh_node := node as MeshInstance3D
		var mesh_bounds := mesh_node.get_aabb() * mesh_node.global_transform
		if not has_bounds:
			combined_bounds = mesh_bounds
			has_bounds = true
		else:
			combined_bounds = combined_bounds.merge(mesh_bounds)
	print("MATAR_MODEL_BOUNDS: scale=", ranger_model.scale, " mesh_count=", model_meshes.size(), " bounds=", combined_bounds)
	for frame in range(90):
		await process_frame
	for camera_node in game.find_children("*", "Camera3D", true, false):
		var candidate := camera_node as Camera3D
		candidate.current = candidate == arena_camera
	# Keep the real gameplay follow-camera transform after its 90-frame settle.
	# Do not teleport it for screenshots: the previous forced angle looked past
	# the playable terrain and produced a false blank-world capture.
	print("MATAR_RENDER_ACTIVE_CAMERA: ", get_root().get_camera_3d(), " position=", arena_camera.global_position, " rotation=", arena_camera.global_rotation, " visible_arena=", arena.is_visible_in_tree())
	await RenderingServer.frame_post_draw
	var viewport_image := root.get_viewport().get_texture().get_image()
	if viewport_image.is_empty():
		push_error("MATAR_RENDER_FAIL: viewport image is empty")
		quit(1)
		return
	# Measure the actual 3D playfield independently of the HUD. A blank sky
	# capture must fail validation instead of being mistaken for a rendered arena.
	var background_sample := viewport_image.get_pixel(640, 200)
	var world_pixels := 0
	for y in range(150, viewport_image.get_height()):
		for x in range(180, 960):
			var pixel := viewport_image.get_pixel(x, y)
			var color_delta := Vector3(pixel.r - background_sample.r, pixel.g - background_sample.g, pixel.b - background_sample.b)
			if color_delta.length() > 0.075:
				world_pixels += 1
	print("MATAR_RENDER_WORLD_PIXELS: ", world_pixels, " background=", background_sample)
	if world_pixels < 12000:
		push_error("MATAR_RENDER_FAIL: arena playfield is mostly empty; world pixels=%d" % world_pixels)
		quit(1)
		return
	var output_path := OS.get_user_data_dir().path_join("ranger_preview.png")
	var save_error := viewport_image.save_png(output_path)
	if save_error != OK:
		push_error("MATAR_RENDER_FAIL: could not save preview, error=%d" % save_error)
		quit(1)
		return
	print("MATAR_RENDER_PREVIEW: ", output_path, " size=", viewport_image.get_width(), "x", viewport_image.get_height())
	quit(0)
