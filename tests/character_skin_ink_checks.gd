extends SceneTree
## The base shader templates also serve low-detail actors, and may be shared
## across rooms. Preview recolouring must not bleed through to another actor.
const Factory := preload("res://engine/character/character_factory.gd")
const Profile := Factory.Profile

func _initialize() -> void:
	_run.call_deferred()

func _skin_ink(actor: MorphAvatar, face := false) -> ShaderMaterial:
	for part in actor.sources:
		for i in part.roles.size():
			var role: String = part.roles[i]
			if not role.ends_with("_SKIN") or role.contains("Face") != face: continue
			var paint: ShaderMaterial = part.materials[i]
			return paint.next_pass
	return null

func _run() -> void:
	var factory := Factory.new()
	var room := Node3D.new()
	root.add_child(room)
	for index in 3:
		var data := Profile.defaults("male" if index == 2 else "female")
		data.outfit_base = mini(index, 1)
		var preview := factory.detailed()
		root.add_child(preview)
		preview.build(data)
		var visitor := factory.spawn(room, data)
		var crowd := factory.spawn(room, data, 0., 1, false)
		var ink := _skin_ink(preview)
		var face := _skin_ink(preview, true)
		var neighbour := _skin_ink(visitor)
		var fallback := _skin_ink(crowd)
		assert(ink and face and neighbour and fallback)
		assert(ink != neighbour and ink != fallback and ink != face)
		var original: Color = ink.get_shader_parameter("outline_color")
		var previous: Color = fallback.get_shader_parameter("outline_color")
		var chin: Color = face.get_shader_parameter("outline_color")
		assert(original == neighbour.get_shader_parameter("outline_color"))
		assert(ink.get_shader_parameter("width") < face.get_shader_parameter("width"))
		for tone in ["#865c4b", "#d4ac84", "#f5ddd0"]:
			var darker := data.merged({"skin_color":tone}, true)
			preview.build(darker)
			var updated: Color = _skin_ink(preview).get_shader_parameter("outline_color")
			assert(updated.r < Color(tone).r and updated.g < Color(tone).g)
			assert(updated.r > updated.b and updated != original)
			assert(_skin_ink(preview, true).get_shader_parameter("outline_color") == chin)
			assert(neighbour.get_shader_parameter("outline_color") == original)
			assert(fallback.get_shader_parameter("outline_color") == previous)
		preview.build(data)
		assert(_skin_ink(preview).get_shader_parameter("outline_color") == original)
		preview.free()
		visitor.free()
		crowd.free()
		await process_frame
	room.free()
	print("CHARACTER_SKIN_INK_OK")
	quit()
