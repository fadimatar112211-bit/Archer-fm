extends SceneTree

const PREVIEW_SCENE := "res://scenes/heroes/ranger_preview.tscn"
const OUTPUT_DIR := "res://reports/ranger_visual"
const REQUIRED_CAPTURES := ["01_front", "05_face_closeup", "pose_idle", "pose_run", "pose_attack", "pose_dodge"]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed := load(PREVIEW_SCENE) as PackedScene
	if packed == null:
		_fail("Could not load Ranger preview scene.")
		return
	var preview := packed.instantiate()
	if preview == null:
		_fail("Could not instantiate Ranger preview scene.")
		return
	root.add_child(preview)
	current_scene = preview

	# ranger_preview.gd captures from its own proven active viewport after the
	# imported model and animation player are ready. Wait for all six images.
	for frame in range(90):
		await process_frame
	await RenderingServer.frame_post_draw

	var report := PackedStringArray()
	report.append("MATAR RANGER VISUAL CAPTURE")
	var previous_pose_data: PackedByteArray = []
	for capture_name in REQUIRED_CAPTURES:
		var file_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(capture_name + ".png"))
		var capture := Image.new()
		var load_error := capture.load(file_path)
		if load_error != OK or capture.is_empty():
			_fail("Missing or unreadable Ranger capture: " + capture_name)
			return
		if capture.get_width() != 1280 or capture.get_height() != 720:
			_fail("Unexpected capture dimensions for " + capture_name + ": " + str(capture.get_size()))
			return

		var warm_pixels := _count_ranger_color_pixels(capture)
		if warm_pixels < 100:
			_fail("Ranger is not visible in " + capture_name + "; warm character samples=" + str(warm_pixels))
			return
		report.append("capture=%s" % capture_name)
		report.append("warm_character_pixels_%s=%d" % [capture_name, warm_pixels])

		if capture_name.begins_with("pose_"):
			var current_data := capture.get_data()
			if not previous_pose_data.is_empty() and current_data == previous_pose_data:
				_fail("Animation pose image is identical to the previous pose: " + capture_name)
				return
			previous_pose_data = current_data

	var report_path := OUTPUT_DIR.path_join("ranger_visual_report.txt")
	var report_file := FileAccess.open(report_path, FileAccess.WRITE)
	if report_file == null:
		_fail("Could not write Ranger visual report.")
		return
	for line in report:
		report_file.store_line(line)
	report_file.close()
	print("MATAR_RANGER_STUDIO_CAPTURE: PASS")
	print("MATAR_RANGER_STUDIO_CAPTURE_DIR: ", ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)

func _count_ranger_color_pixels(capture: Image) -> int:
	# Sample the stable studio background and floor from opposite corners.
	# The old red-pixel heuristic counted floor/shadow noise as the character,
	# allowing completely empty animation captures to pass.
	var background := capture.get_pixel(5, 5)
	var floor_sample := capture.get_pixel(5, capture.get_height() - 5)
	var count := 0
	for y in range(int(capture.get_height() * 0.15), int(capture.get_height() * 0.85), 2):
		for x in range(int(capture.get_width() * 0.25), int(capture.get_width() * 0.75), 2):
			var pixel := capture.get_pixel(x, y)
			var pixel_rgb := Vector3(pixel.r, pixel.g, pixel.b)
			var background_rgb := Vector3(background.r, background.g, background.b)
			var floor_rgb := Vector3(floor_sample.r, floor_sample.g, floor_sample.b)
			var background_distance: float = pixel_rgb.distance_to(background_rgb)
			var floor_distance: float = pixel_rgb.distance_to(floor_rgb)
			if background_distance > 0.12 and floor_distance > 0.12:
				count += 1
	return count

func _fail(message: String) -> void:
	push_error("MATAR_RANGER_STUDIO_CAPTURE_FAIL: " + message)
	quit(1)
