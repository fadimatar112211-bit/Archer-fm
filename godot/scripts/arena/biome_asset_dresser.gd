extends Node

const ASSET_ROOT := "res://assets/environment/vegetation/"

func _ready() -> void:
	call_deferred("_populate_environment")


func _populate_environment() -> void:
	var arena := get_parent().get_node_or_null("Arena")
	if arena == null:
		push_warning("MATAR environment dressing: Arena node is missing.")
		return

	var assets: Dictionary = {}
	var model_names := ["Pine", "Tree", "Bush", "Fern", "Rock Medium", "Grass Wispy", "Dead Tree"]
	for model_name in model_names:
		var model_path: String = ASSET_ROOT + String(model_name) + ".glb"
		if ResourceLoader.exists(model_path):
			var packed := load(model_path) as PackedScene
			if packed != null:
				assets[model_name] = packed

	if assets.is_empty():
		push_warning("MATAR environment dressing: optional CC0 nature assets are not staged; using built-in arena dressing.")
		return

	var placements := [
		["Pine", -19.0, 7.0, 0.88], ["Pine", -16.0, 17.0, 1.02],
		["Tree", -10.0, 18.0, 0.92], ["Tree", -7.0, 9.0, 0.84],
		["Pine", 8.0, -18.0, 0.88], ["Pine", 15.0, -17.0, 1.02],
		["Dead Tree", 8.0, 18.0, 0.90], ["Dead Tree", -18.0, -17.0, 0.94],
		["Bush", -18.0, 4.0, 0.90], ["Bush", -14.0, 8.0, 1.05],
		["Bush", -8.0, 14.0, 0.92], ["Bush", 18.0, -18.0, 0.90],
		["Fern", -17.0, 10.0, 0.90], ["Fern", -12.0, 6.0, 0.85],
		["Grass Wispy", -18.0, 6.0, 1.0], ["Grass Wispy", -11.0, 10.0, 1.1],
		["Rock Medium", -20.0, -13.0, 0.82], ["Rock Medium", -15.0, -19.0, 0.92],
		["Rock Medium", -7.0, -16.0, 0.78], ["Rock Medium", 13.0, -12.0, 0.92],
		["Rock Medium", 19.0, -6.0, 0.78], ["Rock Medium", 17.0, 18.0, 0.88]
	]

	var placed := 0
	for placement in placements:
		var model_name: String = placement[0]
		if not assets.has(model_name):
			continue
		var instance := (assets[model_name] as PackedScene).instantiate() as Node3D
		if instance == null:
			continue
		arena.add_child(instance)
		var x: float = placement[1]
		var z: float = placement[2]
		var scale_factor: float = placement[3]
		var ground_y := float(arena.call("_terrain_height", x, z))
		var model_bounds := AABB()
		var has_model_bounds := false
		for mesh_node in instance.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			var mesh_bounds: AABB = mesh_instance.get_aabb() * mesh_instance.global_transform
			if not has_model_bounds:
				model_bounds = mesh_bounds
				has_model_bounds = true
			else:
				model_bounds = model_bounds.merge(mesh_bounds)
		if not has_model_bounds or model_bounds.size.y <= 0.001:
			instance.queue_free()
			continue
		var target_height := 1.0
		match model_name:
			"Pine":
				target_height = 4.2
			"Tree":
				target_height = 3.8
			"Dead Tree":
				target_height = 3.3
			"Bush":
				target_height = 0.95
			"Fern":
				target_height = 0.9
			"Grass Wispy":
				target_height = 0.55
			"Rock Medium":
				target_height = 1.25
		var normalized_scale := target_height / model_bounds.size.y * scale_factor
		instance.name = "CC0_" + model_name.replace(" ", "") + "_" + str(placed)
		instance.scale = Vector3.ONE * normalized_scale
		instance.rotation.y = randf_range(0.0, TAU)
		instance.position = Vector3(
			x - model_bounds.get_center().x * normalized_scale,
			ground_y - model_bounds.position.y * normalized_scale,
			z - model_bounds.get_center().z * normalized_scale
		)
		instance.add_to_group("biome_imported_environment")
		if x < 0.0 and z < -3.0:
			instance.add_to_group("biome_volcano")
		elif x >= 0.0 and z < -3.0:
			instance.add_to_group("biome_snow")
		elif x < 0.0:
			instance.add_to_group("biome_forest")
		else:
			instance.add_to_group("biome_desert")
		placed += 1

	print("MATAR_ENVIRONMENT_ASSETS: placed=", placed, " loaded_models=", assets.size())
