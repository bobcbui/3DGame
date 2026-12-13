extends SceneTree
## A model change invalidates materials and attachments even if the player's
## body values and clothes did not change. Plain recoloring must keep the rig.

const Profile := preload("res://scripts/character_profile.gd")
const Fit := preload("res://scripts/wardrobe_fitted_mesh.gd")
var skeletons: Array[int] = []
var failures: Array[String] = []
var checked_surfaces := 0


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var actor := MorphAvatar.new()
	root.add_child(actor)
	actor.skeleton_rebuilt.connect(_verify_ready.bind(actor))
	var look := Profile.defaults()
	look.body_build = 72.0
	for base in [0, 1, 0]:
		look.outfit_base = base
		actor.build(look)
		look.hair_color = "#834F34"
		actor.build(look)
		await process_frame
	actor.build(Profile.defaults("male"))
	actor.build(look)
	actor.free()
	await process_frame
	if skeletons.size() != 5 or checked_surfaces < 8:
		failures.append("unexpected rebuilds or no fitted surfaces")
	for error in failures: push_error(error)
	if failures.is_empty():
		print("CHARACTER_REBIND_OK rigs=", skeletons.size(), " surfaces=", checked_surfaces)
	quit(int(not failures.is_empty()))


func _verify_ready(actor: MorphAvatar) -> void:
	var rig := actor.skeleton
	if not is_instance_valid(rig) or rig.get_instance_id() in skeletons:
		failures.append("invalid or repeated skeleton")
		return
	skeletons.append(rig.get_instance_id())
	if actor.masculine: return
	for source in actor.sources:
		for i in source.roles.size():
			if Fit.original_cut(source.roles[i], actor.current_style) < 0: continue
			var paint := source.materials[i] as ShaderMaterial
			checked_surfaces += 1
			var expected := actor.body_shape.last_shape
			if paint.get_shader_parameter("fit_shape") != expected:
				failures.append("missing base fit on %s" % source.roles[i])
			var outline := paint.next_pass as ShaderMaterial
			if outline and outline.get_shader_parameter("fit_shape") != expected:
				failures.append("missing outline fit on %s" % source.roles[i])
