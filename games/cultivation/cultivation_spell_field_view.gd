extends RefCounted

const SANDSEAL_DELAY := 0.65
const SPRING_PULSE_LIFE := 0.40

static func create(parent: Node3D, field: Dictionary) -> Node3D:
	var root := Node3D.new()
	var kind: String = field.kind
	root.name = {"starfall": "StarfallField", "tide_pool": "TideField",
		"mountain_quake": "QuakeField", "sandseal": "SandsealField", "springwell": "SpringwellField"}[kind]
	parent.add_child(root)
	match kind:
		"sandseal":
			_create_sandseal(root, field)
			return root
		"springwell":
			_create_springwell(root, field)
			return root
	var radius := float(field.radius)
	var tint: Color = field.tint
	var stars := kind == "starfall"
	var quake := kind == "mountain_quake"
	var trim := _paint(tint.lightened(0.24), 0.82)
	var ink := _paint(tint, 0.62)
	var fill := _paint(tint, 0.12)
	var disk := CylinderMesh.new()
	disk.rings = 0
	disk.bottom_radius = radius * 0.99
	disk.top_radius = radius * 0.99
	disk.height = 0.016
	disk.radial_segments = 56
	_piece(root, disk, Vector3.UP * 0.078, fill)
	_ring(root, radius, maxf(0.041, radius * 0.023), 0.102, trim)
	_ring(root, radius * 0.86, maxf(0.020, radius * 0.014), 0.111, ink).name = "InnerRing"
	var runes := Node3D.new()
	runes.name = "Runes"
	root.add_child(runes)
	var count := 6
	var turn_rate := -0.49
	if stars:
		count = 4 if field.form == "focus" else (9 if field.form == "shower" else 7)
		turn_rate = 0.39
	elif quake:
		count = 8
		turn_rate = 0.0
	else:
		match field.get("rune", ""):
			"returning":
				count = 8
				turn_rate = -0.36
			"stacked":
				count = 4
				turn_rate = -0.68
	for index in count:
		var angle := float(index) * TAU / count
		var radial := Vector3(sin(angle), 0, cos(angle))
		var tile := BoxMesh.new()
		tile.size = Vector3(radius * 0.058, 0.019, radius * (0.112 if stars else 0.167))
		var mark := _piece(runes, tile, radial * radius * (0.70 if stars else 0.66) + Vector3.UP * 0.119, trim)
		mark.rotation.y = angle if stars or quake else angle + PI * 0.5
		var spark := BoxMesh.new()
		spark.size = Vector3(0.075, 0.075, 0.075) * clampf(radius, 0.7, 1.75)
		var accent := _piece(runes, spark, radial * radius * 0.92 + Vector3.UP * 0.15, trim)
		accent.rotation = Vector3(0.58, angle, PI * 0.25)
	root.set_meta("trim", trim)
	root.set_meta("ink", ink)
	root.set_meta("fill", fill)
	root.set_meta("stars", stars)
	root.set_meta("quake", quake)
	root.set_meta("turn_rate", turn_rate)
	update(root, field)
	return root

static func update(root: Node3D, field: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	root.position = field.point
	match field.kind:
		"sandseal":
			_update_sandseal(root, field)
			return
		"springwell":
			_update_springwell(root, field)
			return
	var left := float(field.left)
	var age := maxf(0.0, float(field.duration) - left)
	var stars: bool = root.get_meta("stars")
	var quake: bool = root.get_meta("quake")
	var pulses := int(field.pulses)
	var fade := smoothstep(0.0, 0.32 if stars else 0.56, left)
	var glow := 0.5 + 0.5 * cos(age * (12.0 if stars else 5.8))
	if quake:
		fade = 1.0
		glow = smoothstep(0.0, float(field.duration), age)
	var trim := root.get_meta("trim") as StandardMaterial3D
	var ink := root.get_meta("ink") as StandardMaterial3D
	var fill := root.get_meta("fill") as StandardMaterial3D
	trim.albedo_color.a = (0.62 + 0.24 * glow) * fade
	ink.albedo_color.a = (0.35 + 0.36 * glow) * fade
	fill.albedo_color.a = (0.075 + 0.072 * glow + minf(0.04, pulses * 0.018)) * fade
	var runes := root.get_node("Runes") as Node3D
	runes.rotation.y = age * float(root.get_meta("turn_rate"))
	var radius := 0.92 + glow * 0.08 if stars else 0.86 + glow * 0.14
	if quake:
		radius = lerpf(0.36, 1.15, glow)
	var ring := root.get_node("InnerRing") as Node3D
	ring.scale = Vector3(radius, 1.0, radius)

static func _create_sandseal(root: Node3D, field: Dictionary) -> void:
	var radius := float(field.radius)
	var tint: Color = field.tint
	var gold := _paint(tint.lerp(Color("ffe7ab"), 0.54), 0.94)
	var knot := _paint(tint.lerp(Color("fff3cf"), 0.7), 0.82)
	var shadow := _paint(Color("352719").lerp(tint, 0.12), 0.27)
	var disk := CylinderMesh.new()
	disk.rings = 0
	disk.top_radius = radius * 0.985
	disk.bottom_radius = disk.top_radius
	disk.height = 0.012
	disk.radial_segments = 32
	_piece(root, disk, Vector3.UP * 0.077, shadow)
	_ring(root, radius, radius * 0.069, 0.107, gold)
	_ring(root, radius * 0.78, radius * 0.042, 0.117, knot).name = "SealSweep"

	var seal := Node3D.new()
	seal.name = "SealCorners"
	root.add_child(seal)
	var scale_mark := BoxMesh.new()
	scale_mark.size = Vector3(radius * 0.058, 0.014, radius * 0.26)
	for i in 4:
		var bearing := PI * 0.25 + i * PI * 0.5
		var direction := Vector3(sin(bearing), 0.0, cos(bearing))
		var mark := _piece(seal, scale_mark, direction * radius * 0.63 + Vector3.UP * 0.127, knot)
		mark.rotation.y = bearing
	var heart := BoxMesh.new()
	heart.size = Vector3(radius * 0.30, 0.013, radius * 0.30)
	var center := _piece(seal, heart, Vector3.UP * 0.131, knot)
	center.rotation.y = PI * 0.25
	root.set_meta("trim", gold)
	root.set_meta("ink", knot)
	root.set_meta("fill", shadow)
	update(root, field)

static func _update_sandseal(root: Node3D, field: Dictionary) -> void:
	var duration := float(field.duration)
	var delay := clampf(float(field.get("delay", SANDSEAL_DELAY)), 0.001, maxf(0.001, duration))
	var age := clampf(duration - float(field.left), 0.0, duration)
	var impacted := int(field.pulses) > 0 if field.has("pulses") else age >= delay
	var trim := root.get_meta("trim") as StandardMaterial3D
	var ink := root.get_meta("ink") as StandardMaterial3D
	var fill := root.get_meta("fill") as StandardMaterial3D
	var seal := root.get_node("SealCorners") as Node3D
	var sweep := root.get_node("SealSweep") as Node3D
	var tint: Color = field.tint
	if impacted:
		var flare := smoothstep(0.0, maxf(0.001, duration - delay), maxf(0.0, age - delay))
		var fade := 1.0 - flare
		trim.albedo_color = Color(tint.lerp(Color("fff4d6"), 0.68), fade)
		ink.albedo_color.a = fade * 0.93
		fill.albedo_color = Color(tint.lerp(Color("ffda91"), 0.36), fade * 0.36)
		var size_factor := lerpf(0.42, 1.22, flare)
		sweep.scale = Vector3(size_factor, 1.0, size_factor)
		seal.scale = Vector3.ONE * lerpf(0.76, 1.16, flare)
	else:
		var charge := smoothstep(0.0, delay, age)
		trim.albedo_color = Color(tint.lerp(Color("ffe7ab"), 0.54), lerpf(0.66, 0.99, charge))
		ink.albedo_color.a = lerpf(0.50, 0.96, charge)
		fill.albedo_color = Color(Color("352719").lerp(tint, 0.12), lerpf(0.23, 0.34, charge))
		var size_factor := lerpf(1.0, 0.43, charge)
		sweep.scale = Vector3(size_factor, 1.0, size_factor)
		seal.scale = Vector3.ONE * lerpf(1.0, 0.76, charge)

static func _create_springwell(root: Node3D, field: Dictionary) -> void:
	var radius := float(field.radius)
	var tint: Color = field.tint
	var rim := _paint(tint.lerp(Color("c4f9d4"), 0.56), 0.76)
	var ripple := _paint(tint.lerp(Color("ebfff0"), 0.72), 0.0)
	var basin := _paint(tint.lerp(Color("2d6359"), 0.53), 0.14)
	var drop := _paint(tint.lerp(Color("c9f9db"), 0.42), 0.8)
	var disk := CylinderMesh.new()
	disk.rings = 0
	disk.top_radius = radius * 0.99
	disk.bottom_radius = disk.top_radius
	disk.height = 0.014
	disk.radial_segments = 48
	_piece(root, disk, Vector3.UP * 0.077, basin)
	_ring(root, radius, maxf(0.025, radius * 0.026), 0.11, rim)
	_ring(root, radius * 0.23, maxf(0.012, radius * 0.011), 0.118, rim)
	_ring(root, radius, maxf(0.027, radius * 0.038), 0.14, ripple).name = "SpringRipple"

	var leaf := PrismMesh.new()
	leaf.size = Vector3(radius * 0.105, radius * 0.14, 0.017)
	for index in 5:
		var heading := TAU * index / 5.0
		var radial := Vector3(sin(heading), 0.0, cos(heading))
		var sprout := _piece(root, leaf, radial * radius * 0.83 + Vector3.UP * 0.17, rim)
		sprout.rotation = Vector3(PI * 0.35, heading, 0)
	var seed := SphereMesh.new()
	seed.radius = radius * 0.071
	seed.height = radius * 0.245
	seed.radial_segments = 8
	seed.rings = 4
	_piece(root, seed, Vector3.UP * 0.33, drop).name = "SpringSeed"
	root.set_meta("trim", rim)
	root.set_meta("ink", ripple)
	root.set_meta("fill", basin)
	root.set_meta("drop", drop)
	update(root, field)

static func _update_springwell(root: Node3D, field: Dictionary) -> void:
	var left := float(field.left)
	var age := maxf(0.0, float(field.duration) - left)
	var pulses := int(field.get("pulses", 0))
	var interval := maxf(0.001, float(field.get("interval", 1.0)))
	var since_pulse := maxf(0.0, age - pulses * interval)
	var wave := smoothstep(0.0, SPRING_PULSE_LIFE, since_pulse)
	var flare := 1.0 - wave if pulses > 0 else 0.0
	var fade := smoothstep(0.0, 0.26, left)
	var trim := root.get_meta("trim") as StandardMaterial3D
	var ink := root.get_meta("ink") as StandardMaterial3D
	var fill := root.get_meta("fill") as StandardMaterial3D
	var drop := root.get_meta("drop") as StandardMaterial3D
	trim.albedo_color.a = (0.71 + 0.24 * flare) * fade
	ink.albedo_color.a = 0.90 * flare * fade
	fill.albedo_color.a = (0.12 + 0.13 * flare) * fade
	drop.albedo_color.a = (0.68 + 0.24 * flare) * fade
	var ripple := root.get_node("SpringRipple") as Node3D
	ripple.visible = flare > 0.0
	var spread := lerpf(0.20, 0.98, wave)
	ripple.scale = Vector3(spread, 1.0, spread)
	var seed := root.get_node("SpringSeed") as Node3D
	seed.position.y = 0.33 + sin(age * TAU * 0.55) * 0.048 + flare * 0.18

static func _ring(parent: Node3D, radius: float, width: float, y: float, material: Material) -> MeshInstance3D:
	var rim := TorusMesh.new()
	rim.inner_radius = maxf(0.001, radius - width)
	rim.outer_radius = radius
	rim.rings = 56
	rim.ring_segments = 6
	return _piece(parent, rim, Vector3.UP * y, material)

static func _piece(parent: Node3D, geometry: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.position = position
	mesh.mesh = geometry
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _paint(tint: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(tint, alpha)
	return material
