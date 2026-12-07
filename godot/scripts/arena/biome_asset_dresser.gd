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

	# The same authored asset quality is carried across all four quadrants.
	# Forest keeps its lush broadleaf canopy; snow uses layered pines and stone;
	# desert uses sparse deadwood and exposed rock; volcano uses charred trees
	# and dense basalt-like rock clusters. Keep the central combat lane open.
	var placements := [
		# FOREST — layered canopy, understory and ground cover.
		["Tree", -20.0, 7.0, 1.00], ["Pine", -17.0, 17.0, 0.96],
		["Tree", -12.0, 19.0, 1.04], ["Tree", -8.0, 16.0, 0.90],
		["Pine", -19.0, 13.0, 0.88], ["Tree", -6.0, 10.0, 0.94],
		["Bush", -19.0, 4.0, 1.00], ["Bush", -15.0, 8.0, 1.08],
		["Bush", -10.0, 13.0, 0.96], ["Bush", -7.0, 18.0, 0.90],
		["Fern", -17.0, 10.0, 1.05], ["Fern", -12.0, 6.0, 0.92],
		["Fern", -7.0, 7.0, 0.90], ["Grass Wispy", -18.0, 6.0, 1.10],
		["Grass Wispy", -11.0, 10.0, 1.15],
		# SNOW — tall conifers, wind-exposed rock and sparse low cover.
		["Pine", 7.0, -18.0, 1.08], ["Pine", 13.0, -19.0, 1.16],
		["Pine", 19.0, -14.0, 0.98], ["Pine", 7.0, -8.0, 0.92],
		["Pine", 18.0, -6.0, 1.04], ["Rock Medium", 5.5, -19.0, 1.00],
		["Rock Medium", 11.0, -15.0, 0.92], ["Rock Medium", 20.0, -19.0, 1.10],
		["Rock Medium", 18.0, -10.0, 0.88], ["Rock Medium", 5.0, -6.0, 0.82],
		# DESERT — widely spaced dead trees and weathered rock outcrops.
		["Dead Tree", 7.0, 18.0, 1.10], ["Dead Tree", 18.0, 18.0, 0.96],
		["Dead Tree", 20.0, 7.0, 0.88], ["Rock Medium", 6.0, 8.0, 0.94],
		["Rock Medium", 13.0, 12.0, 1.10], ["Rock Medium", 19.0, 14.0, 1.02],
		["Rock Medium", 9.0, 20.0, 0.86], ["Rock Medium", 17.0, 3.0, 0.90],
		["Bush", 5.5, 15.0, 0.62], ["Bush", 15.0, 6.0, 0.58],
		# VOLCANO — burnt silhouettes and broken volcanic rock fields.
		["Dead Tree", -19.0, -17.0, 1.08], ["Dead Tree", -8.0, -18.0, 0.96],
		["Dead Tree", -19.0, -7.0, 0.90], ["Rock Medium", -20.0, -12.0, 1.12],
		["Rock Medium", -14.0, -19.0, 1.04], ["Rock Medium", -8.0, -14.0, 1.08],
		["Rock Medium", -19.0, -4.5, 0.92], ["Rock Medium", -5.5, -7.0, 0.88]
	]

	var placed := 0
	for placement in placements:
		var model_name: String = placement[0]
		if not assets.has(model_name):
			continue
		var instance := (assets[model_name] as PackedScene).instantiate() as Node3D
		if instance == null:
			continue
		var x: float = placement[1]
		var z: float = placement[2]
		var scale_factor: float = placement[3]
		var model_bounds := AABB()
		var has_model_bounds := false
		for mesh_node in instance.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			# Imported GLB instances are not in the SceneTree yet, so global_transform
			# is unavailable here. Accumulate local transforms up to the scene root.
			var mesh_relative_transform := Transform3D.IDENTITY
			var transform_node: Node = mesh_instance
			while transform_node != instance:
				if transform_node is Node3D:
					mesh_relative_transform = (transform_node as Node3D).transform * mesh_relative_transform
				transform_node = transform_node.get_parent()
				if transform_node == null:
					break
			var mesh_bounds: AABB = mesh_instance.get_aabb() * mesh_relative_transform
			# Some staged environment packs include oversized, nearly-flat ground
			# discs beneath the actual prop. They render as pale floating plates in
			# the arena camera, so discard only broad, paper-thin meshes.
			var horizontal_span := maxf(mesh_bounds.size.x, mesh_bounds.size.z)
			var horizontal_depth := minf(mesh_bounds.size.x, mesh_bounds.size.z)
			var vertical_ratio := mesh_bounds.size.y / maxf(horizontal_span, 0.001)
			# Reject broad shallow bases and decorative ground discs. The CI arena
			# preview still shows pale plate-like meshes because some pack bases are
			# thicker and narrower than the original filter allowed. Narrow foliage
			# cards remain valid because their smaller horizontal axis stays below
			# this threshold.
			if horizontal_span > 0.85 and horizontal_depth > 0.45 and vertical_ratio < 0.30:
				mesh_instance.free()
				continue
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
		var ground_y := float(arena.call("_terrain_height", x, z))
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
		arena.add_child(instance)
		placed += 1

	print("MATAR_ENVIRONMENT_ASSETS: placed=", placed, " loaded_models=", assets.size())
