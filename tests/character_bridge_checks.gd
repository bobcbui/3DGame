extends SceneTree
## A mirrored eye offset can pull the two sides of the nose through one another.
## Test the face presets both intact and with every mix of brows, nose and lips.
const Rig := preload("res://engine/character/hybrid_rig.gd")
const Profile := preload("res://scripts/character_profile.gd")
var looks := 0
var flipped := 0
var compressed := 0
var max_error := 0.
var min_area := INF

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor := Rig.new()
	root.add_child(actor)
	for style in 3:
		var data := Profile.defaults("male" if style == 2 else "female")
		data.outfit_base = mini(1, style)
		actor.build(data)
		var before := looks
		for source in actor.sources:
			if source.node != actor.expression_face: continue
			for i in source.roles.size():
				var role: String = source.roles[i]
				if "Face" in role and role.ends_with("_SKIN"):
					_check_skin(actor, data, source.arrays[i], role)
		assert(looks > before)
		await process_frame
	print("looks=", looks, " native=", actor.native_geometry, " flipped=", flipped,
			" compressed=", compressed, " min_area=", min_area, " max_error=", max_error)
	actor.free()
	if flipped or compressed or max_error > .000001:
		quit(1)
		return
	print("CHARACTER_NOSE_BRIDGE_OK")
	quit()

func _check_skin(actor: Rig, data: Dictionary, arrays: Array, role: String) -> void:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points := {}
	var triangles := PackedInt32Array()
	var normals := PackedVector3Array()
	for i in range(0, ids.size(), 3):
		var p := rest[ids[i]]
		var q := rest[ids[i + 1]]
		var r := rest[ids[i + 2]]
		var center := (p + q + r) / 3.
		if center.z > -.04 or absf(center.x) > .020 or absf(center.y - actor.eye_y) > .043: continue
		var area := (q - p).cross(r - p)
		if area.length_squared() < 1e-18: continue
		normals.append(area)
		for j in 3:
			var id := ids[i + j]
			if not points.has(id): points[id] = points.size()
			triangles.append(points[id])
	assert(not normals.is_empty())
	var region := PackedVector3Array()
	for id: int in points: region.append(rest[id])
	var groups := Profile.FEATURE_GROUPS
	for face in Profile.face_styles(data.gender).size():
		var base := data.merged(Profile.face_choice(data.gender, face), true)
		var choices := [base]
		for group in 3:
			var next := []
			for option in groups[group][2].size():
				for prior: Dictionary in choices:
					next.append(prior.merged(Profile.feature_choice(data.gender, group, option), true))
			choices = next
		choices.append(base)
		for look: Dictionary in choices:
			actor.settings = look
			var fitted := actor._fit_vertices(region, role, actor._morph_coefficients())
			if actor.native_geometry:
				for k in region.size():
					max_error = maxf(max_error, fitted[k].distance_to(actor._deform(region[k], role)))
			for k in normals.size():
				var p := fitted[triangles[3*k]]
				var q := fitted[triangles[3*k+1]]
				var r := fitted[triangles[3*k+2]]
				var n := (q - p).cross(r - p)
				if n.dot(normals[k]) <= 0.: flipped += 1
				var ratio := n.length() / normals[k].length()
				min_area = minf(min_area, ratio)
				if ratio < .5: compressed += 1
			looks += 1
