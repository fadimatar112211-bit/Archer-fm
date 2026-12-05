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
		["Pine", -20.0, 19.0, 0.95], ["Tree", -13.0, 12.0, 0.90],
		["Pine", 8.0, -18.0, 0.88], ["Pine", 15.0, -17.0, 1.02],
		["Pine", 19.0, -9.0, 0.92], ["Tree", 10.0, -10.0, 0.84],
		["Dead Tree", 8.0, 18.0, 0.90], ["Dead Tree", 18.0, 13.0, 1.05],
		["Dead Tree", -18.0, -17.0, 0.94], ["Dead Tree", -9.0, -11.0, 0.82],
		["Bush", -18.0, 4.0, 0.90], ["Bush", -14.0, 8.0, 1.05],
		["Bush", -8.0, 14.0, 0.92], ["Bush", -19.0, 14.0, 0.86],
		["Bush", -11.0, 19.0, 1.00], ["Bush", 18.0, -18.0, 0.90],
		["Fern", -17.0, 10.0, 0.90], ["Fern", -12.0, 6.0, 0.85],
		["Fern", -8.0, 18.0, 0.95], ["Fern", -20.0, 2.0, 0.82],
		["Grass Wispy", -18.0, 6.0, 1.0], ["Grass Wispy", -15.0, 5.0, 0.9],
		["Grass Wispy", -11.0, 10.0, 1.1], ["Grass Wispy", -7.0, 16.0, 0.95],
		["Rock Medium", -20.0, -13.0, 0.82], ["Rock Medium", -15.0, -19.0, 0.92],
		["Rock Medium", -7.0, -16.0, 0.78], ["Rock Medium", 7.0, -15.0, 0.84],
		["Rock Medium", 13.0, -12.0, 0.92], ["Rock Medium", 19.0, -6.0, 0.78],
		["Rock Medium", 8.0, 7.0, 0.82], ["Rock Medium", 17.0, 18.0, 0.88]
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
		var ground_y := float(arena.call("_terrain_height", x, z))
		instance.name = "CC0_" + model_name.replace(" ", "") + "_" + str(placed)
		instance.position = Vector3(x, ground_y, z)
		instance.rotation.y = randf_range(0.0, TAU)
		instance.scale = Vector3.ONE * scale_factor
		instance.add_to_group("biome_imported_environment")
		arena.add_child(instance)
		placed += 1

	print("MATAR_ENVIRONMENT_ASSETS: placed=", placed, " loaded_models=", assets.size())
