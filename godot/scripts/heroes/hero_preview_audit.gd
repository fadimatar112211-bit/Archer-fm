extends Node3D

@export var hero_id: String = "hero"
@export var hero_node_path: NodePath = NodePath("Hero")

func _ready() -> void:
	var hero := get_node_or_null(hero_node_path)
	if hero == null:
		_fail("Hero instance was not found at %s." % hero_node_path)
		return

	var animation_player := _find_animation_player(hero)
	if animation_player == null:
		_fail("No AnimationPlayer was found in %s." % hero_id)
		return

	var skeleton := _find_skeleton(hero)
	if skeleton == null:
		_fail("No Skeleton3D was found in %s." % hero_id)
		return

	var bone_count := skeleton.get_bone_count()
	if bone_count <= 0:
		_fail("%s Skeleton3D contains no bones." % hero_id)
		return

	var animation_names := animation_player.get_animation_list()
	if animation_names.is_empty():
		_fail("%s AnimationPlayer contains no imported animations." % hero_id)
		return

	var idle_animation := ""
	for animation_name in animation_names:
		if String(animation_name).to_lower().contains("idle"):
			idle_animation = String(animation_name)
			break

	if idle_animation.is_empty():
		_fail("No animation containing 'idle' was found in %s." % hero_id)
		return

	animation_player.play(idle_animation)
	if not animation_player.is_playing():
		_fail("%s Idle animation did not start." % hero_id)
		return

	var animation_list := ", ".join(animation_names)
	print("MATAR_HERO_AUDIT: hero=", hero_id)
	print("MATAR_HERO_AUDIT: bones=", bone_count)
	print("MATAR_HERO_AUDIT: animation_count=", animation_names.size())
	print("MATAR_HERO_AUDIT: animations=", animation_list)
	print("MATAR_HERO_AUDIT: idle=", idle_animation)
	print("MATAR_HERO_AUDIT: playback=playing")

	var report_dir := ProjectSettings.globalize_path("res://reports")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(report_dir)
	if mkdir_error != OK:
		_fail("Could not create the hero audit report directory.")
		return

	var report := FileAccess.open("res://reports/%s_audit.txt" % hero_id, FileAccess.WRITE)
	if report == null:
		_fail("Could not write %s audit report." % hero_id)
		return

	report.store_line("MATAR %s Godot import audit" % hero_id)
	report.store_line("bones=%d" % bone_count)
	report.store_line("animation_count=%d" % animation_names.size())
	report.store_line("animations=%s" % animation_list)
	report.store_line("idle=%s" % idle_animation)
	report.store_line("playback=playing")
	report.close()

func _fail(message: String) -> void:
	push_error("MATAR_HERO_AUDIT_FAILED: " + message)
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
