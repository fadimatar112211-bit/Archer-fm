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
