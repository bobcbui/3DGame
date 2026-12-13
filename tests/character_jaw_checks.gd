extends SceneTree
## Follow the chin across the lower edge of the head's influence envelope.
## A single frozen vertex here can fold the silhouette of an entire preset.

const Rig := preload("res://engine/character/hybrid_rig.gd")
var faces := 0
var triangles := 0
var largest_stretch := 1.0
var max_error := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actor := Rig.new()
	root.add_child(actor)
	for rig in 3:
		var profile := Rig.Profile.defaults("male" if rig == 2 else "female")
		profile.outfit_base = mini(rig, 1)
		actor.build(profile)
		var before := faces
		for source in actor.sources:
			if source.node != actor.expression_face: continue
			for i in source.roles.size():
				var role: String = source.roles[i]
				if "Face" in role and role.ends_with("_SKIN"):
					_check_surface(actor, profile, source.arrays[i], i, role)
		assert(faces - before == Rig.Profile.face_styles(profile.gender).size())
	print("CHARACTER_JAW_OK faces=", faces, " native=", actor.native_geometry,
			" triangles=", triangles, " max_edge_scale=", largest_stretch, " parity_m=", max_error)
	actor.free()
	quit()


func _check_surface(actor: Rig, profile: Dictionary, arrays: Array, surface: int, role: String) -> void:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var seam := actor.head_y - .03
	var chin := -1
	for i in rest.size():
		if absf(rest[i].x) < .015 and rest[i].z < -.04 and (chin == -1 or rest[i].y < rest[chin].y):
			chin = i
	assert(chin >= 0 and rest[chin].y < seam)
	var rim := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := rest[indices[i]]
		var b := rest[indices[i+1]]
		var c := rest[indices[i+2]]
		if maxf(a.z, maxf(b.z, c.z)) > -.04: continue
		if minf(a.y, minf(b.y, c.y)) < seam and maxf(a.y, maxf(b.y, c.y)) >= seam:
			rim.append(i)
	assert(not rim.is_empty())
	for preset in Rig.Profile.face_styles(profile.gender).size():
		var look := profile.merged(Rig.Profile.face_choice(profile.gender, preset), true)
		actor.build(look)
		var result: PackedVector3Array = actor.expression_face.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var expected: float = (45.0 - look.chin) * .00017
		assert(absf(result[chin].y - rest[chin].y - expected) < .00002, "Stationary chin: %s %s" % [profile.gender, preset])
		for offset in rim:
			var a := indices[offset]
			var b := indices[offset + 1]
			var c := indices[offset + 2]
			var normal := (rest[b] - rest[a]).cross(rest[c] - rest[a])
			var posed := (result[b] - result[a]).cross(result[c] - result[a])
			assert(normal.dot(posed) >= 0.0, "Inverted triangle at %s" % offset)
			triangles += 1
			for k in 3:
				var j := indices[offset+k]
				var next := indices[offset+(k+1)%3]
				max_error = maxf(max_error, actor._deform(rest[j], role).distance_to(result[j]))
				var length := rest[j].distance_to(rest[next])
				if length < .000001: continue
				var ratio := result[j].distance_to(result[next]) / length
				assert(ratio > .6 and ratio < 1.5, "Edge scale %s" % ratio)
				largest_stretch = maxf(largest_stretch, ratio)
		assert(max_error < .000002)
		faces += 1
	# Neck, clothing and hair below the head must stay out of the lower-face morph.
	assert(actor._deform(rest[chin], "Body_SKIN") == rest[chin])
