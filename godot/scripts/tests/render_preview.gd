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
		var active_material := mesh_node.get_active_material(0)
		if active_material is BaseMaterial3D:
			var base_material := active_material as BaseMaterial3D
			var albedo_texture := base_material.albedo_texture
			print("MATAR_MODEL_MATERIAL: ", mesh_node.name, " albedo=", base_material.albedo_color, " albedo_texture=", albedo_texture != null, " vertex_color=", base_material.vertex_color_use_as_albedo, " emission=", base_material.emission_enabled, " emission_energy=", base_material.emission_energy_multiplier, " emission_color=", base_material.emission, " transparency=", base_material.transparency)
	print("MATAR_MODEL_BOUNDS: scale=", ranger_model.scale, " mesh_count=", model_meshes.size(), " bounds=", combined_bounds)
	for frame in range(90):
		await process_frame
	var viewport_image := root.get_viewport().get_texture().get_image()
	if viewport_image.is_empty():
		push_error("MATAR_RENDER_FAIL: viewport image is empty")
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
