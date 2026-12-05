extends RefCounted
## Procedural world-space trails and impact marks for the Compatibility renderer.

const CombatPose := preload("res://games/cultivation/cultivation_combat_pose.gd")
const WeaponView := preload("res://games/cultivation/cultivation_weapon_view.gd")
const TRAIL := preload("res://games/cultivation/assets/spell_trail.gdshader")
const SWORD_WAVE := preload("res://games/cultivation/assets/sword_wave.gdshader")
const PATH_STEPS := 12
const SWORD_WAVE_STEPS := 24
const SWORD_WAVE_TIME := 0.34

static var _leaf_mesh: ImmediateMesh
static var _sword_wave_mesh: ImmediateMesh

static func flight(parent: Node3D, start: Vector3, finish: Vector3, width: float, tint: Color, style: String, design := "") -> Node3D:
	var distance := start.distance_to(finish)
	if not start.is_finite() or not finish.is_finite() or distance < 0.02:
		return null
	var path := PackedVector3Array()
	var direction := start.direction_to(finish)
	var up := Vector3.FORWARD if absf(direction.y) > 0.92 else Vector3.UP
	var side := direction.cross(up).normalized()
	var height := minf(distance * 0.18, 0.86) if style == "arc" else 0.0
	for index in range(PATH_STEPS + 1):
		var fraction := float(index) / PATH_STEPS
		var bend := sin(PI * fraction)
		var point := (finish - start) * fraction + Vector3.UP * (height * bend)
		if style == "lightning":
			point += side * (sin(index * 12.1) * minf(distance * 0.095, 0.32) * bend)
			point += up * (cos(index * 9.31) * 0.14 * bend)
		path.append(point)
	var root := Node3D.new()
	root.name = "SpellFlight"
	root.position = start
	root.set_meta("finish", finish)
	root.set_meta("style", style)
	parent.add_child(root, true)

	var material := ShaderMaterial.new()
	material.shader = TRAIL
	var chroma := Color.from_hsv(tint.h, maxf(tint.s, 0.47), tint.v)
	material.set_shader_parameter("spell_color", chroma)
	var ribbon := ImmediateMesh.new()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := maxf(width, 0.045)
	_strip(ribbon, path, side, span)
	_strip(ribbon, path, side.cross(direction).normalized(), span)
	if style == "lightning":
		for index in [4, 7]:
			var fork := PackedVector3Array([path[index], path[index + 1] + side * 0.27, path[index + 2] + side * 0.45 + up * 0.24])
			_strip(ribbon, fork, up, span * 0.54, float(index) / PATH_STEPS, 2.0 / PATH_STEPS)
	ribbon.surface_end()
	_piece(root, "Trail", ribbon, material)

	var duration := clampf(distance / 50.0, 0.09, 0.22) if style == "tracer" else clampf(distance / 19.0, 0.14, 0.43)
	var fade := 0.34
	var tween := root.create_tween()
	tween.tween_method(func(value: float): material.set_shader_parameter("travel", value), 0.0, 1.0, duration)
	tween.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 1.0, 0.0, fade)
	tween.tween_callback(root.queue_free)
	if style != "line":
		var ember := SphereMesh.new()
		ember.radius = 0.5
		ember.height = 1.0
		ember.radial_segments = 10
		ember.rings = 5
		var core := _paint(chroma.lightened(0.66), 1.0)
		var head := _piece(root, "ProjectileHead", ember, core)
		head.scale = Vector3.ONE * clampf(width * 1.48, 0.11, 0.34)
		if style == "orb":
			var halo := TorusMesh.new()
			halo.inner_radius = 0.68
			halo.outer_radius = 0.91
			halo.rings = 20
			halo.ring_segments = 6
			var ring := _piece(head, "OrbHalo", halo, core)
			ring.rotation.x = 0.8
			root.create_tween().tween_property(ring, "rotation:z", TAU, duration)
		elif style == "tracer":
			var flash := _piece(root, "MuzzleLight", ember, core)
			flash.scale = Vector3.ONE * 0.24
			root.create_tween().tween_property(flash, "scale", Vector3.ZERO, 0.11)
		if design == "firefly_lantern":
			var swarm := Node3D.new()
			swarm.name = "LanternFireflies"
			head.add_child(swarm)
			var glow := _paint(Color("ffe7a0"), 0.96)
			for i in 3:
				var mote := _piece(swarm, "Firefly", ember, glow)
				mote.scale = Vector3.ONE * 0.48
				mote.position = Vector3(cos(i * TAU / 3.0) * 1.4, (i - 1) * 0.42, sin(i * TAU / 3.0) * 1.4)
			root.create_tween().tween_property(swarm, "rotation:y", TAU, duration)
		elif design == "ember_finch":
			var wings := Node3D.new()
			wings.name = "FinchWings"
			head.add_child(wings)
			wings.basis = Basis.looking_at(direction, up)
			for sign_x: float in [-1.0, 1.0]:
				var wing := _piece(wings, "Wing", _fan_leaf(), _paint(Color("ffd27a"), 0.94))
				wing.rotation.z = sign_x * -1.12
				wing.scale = Vector3(0.65, 2.2, 1.0)
				root.create_tween().tween_property(wing, "rotation:z", -sign_x * 1.83, duration)
		var motion := root.create_tween()
		motion.tween_method(_move_head.bind(head, path), 0.0, 1.0, duration)
		motion.tween_property(head, "scale", head.scale * 2.25, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.parallel().tween_property(core, "albedo_color:a", 0.0, 0.16)
	return root

static func sword_wave(parent: Node3D, origin: Vector3, facing: float, weapon: Dictionary) -> void:
	var family := str(weapon.get("family", ""))
	if not CombatPose.has_sword_wave(family) or not origin.is_finite() or not is_finite(facing):
		return
	if _sword_wave_mesh == null:
		_sword_wave_mesh = _build_sword_wave()
	var palette: Array = weapon.get("palette", WeaponView.PALETTES[family])
	var tint: Color = palette[1] if palette.size() == 2 else WeaponView.PALETTES[family][1]
	var material := ShaderMaterial.new()
	material.shader = SWORD_WAVE
	material.set_shader_parameter("sword_color", tint)
	var reach := float(weapon.reach)
	var forward := Vector3.BACK.rotated(Vector3.UP, facing)
	var root := Node3D.new()
	root.name = "SwordWave"
	root.position = origin + Vector3.UP * 0.99 + forward * 0.14
	root.rotation.y = facing
	parent.add_child(root, true)
	var arc := _piece(root, "Crescent", _sword_wave_mesh, material)
	var spread := reach * 0.31
	arc.scale = Vector3(spread * 0.72, 0.88, spread * 0.72)

	if weapon.get("design", "") == "ginkgo_leaf":
		var gold := _paint(Color("f7ce69"), 0.93)
		for i in 5:
			var leaf := _piece(root, "GinkgoLeaf", _fan_leaf(), gold)
			var phase := -0.98 + i * 0.46
			leaf.position = Vector3(sin(phase) * 0.68, -0.18 + i * 0.068, cos(phase) * 0.73)
			leaf.scale = Vector3.ONE * (0.115 + i * 0.012)
			leaf.rotation = Vector3(-0.22, phase, phase)
			var tumble := root.create_tween().set_parallel()
			tumble.tween_property(leaf, "position", leaf.position + Vector3(sin(phase)*0.55, 0.16, cos(phase)*0.70), SWORD_WAVE_TIME)
			tumble.tween_property(leaf, "rotation:z", phase + 1.4, SWORD_WAVE_TIME)
			tumble.tween_property(leaf, "scale", Vector3.ZERO, 0.13).set_delay(0.20)
	var windup := CombatPose.duration(CombatPose.basic(family)) * 0.23
	var tween := root.create_tween().set_parallel()
	tween.tween_method(func(value: float): material.set_shader_parameter("progress", value),
		0.0, 1.0, SWORD_WAVE_TIME).set_delay(windup)
	tween.tween_property(root, "position", root.position + forward * (reach * 0.38), SWORD_WAVE_TIME)\
		.set_delay(windup).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(arc, "scale", Vector3(spread * 1.18, 1.06, spread * 1.18), SWORD_WAVE_TIME)\
		.set_delay(windup).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(root.queue_free)

static func _build_sword_wave() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(SWORD_WAVE_STEPS + 1):
		var fraction := float(index) / SWORD_WAVE_STEPS
		var angle := lerpf(1.36, -1.20, fraction)
		var radial := Vector3(sin(angle), 0.0, cos(angle))
		var outer := radial * (1.32 + 0.26 * cos(angle)) + Vector3.UP * (0.06 + 0.38 * sin(angle))
		var width := pow(maxf(sin(PI * fraction), 0.0), 0.73)
		var inner := outer - (radial * 0.53 + Vector3.UP * 0.48) * width
		_vertex(mesh, inner, Vector2(fraction, 0.0))
		_vertex(mesh, outer, Vector2(fraction, 1.0))
	mesh.surface_end()
	return mesh

static func _move_head(progress: float, head: MeshInstance3D, path: PackedVector3Array) -> void:
	var index := minf(progress * (path.size() - 1), path.size() - 1)
	var segment := mini(floori(index), path.size() - 2)
	head.position = path[segment].lerp(path[segment + 1], index - segment)

static func _strip(mesh: ImmediateMesh, path: PackedVector3Array, span: Vector3, width: float,
		start_uv := 0.0, length_uv := 1.0) -> void:
	var last := path.size() - 1
	for index in range(last):
		var from := path[index]
		var to := path[index + 1]
		var edge := span * width * 1.18
		var a := start_uv + length_uv * float(index) / last
		var b := start_uv + length_uv * float(index + 1) / last
		_vertex(mesh, from - edge, Vector2(a, 0))
		_vertex(mesh, from + edge, Vector2(a, 1))
		_vertex(mesh, to + edge, Vector2(b, 1))
		_vertex(mesh, from - edge, Vector2(a, 0))
		_vertex(mesh, to + edge, Vector2(b, 1))
		_vertex(mesh, to - edge, Vector2(b, 0))

static func _vertex(mesh: ImmediateMesh, point: Vector3, uv: Vector2) -> void:
	mesh.surface_set_uv(uv)
	mesh.surface_add_vertex(point)

static func impact(parent: Node3D, point: Vector3, radius: float, tint: Color) -> void:
	if not point.is_finite() or radius <= 0.0:
		return
	var root := Node3D.new()
	root.name = "SpellImpact"
	root.position = point + Vector3.UP * 0.16
	parent.add_child(root, true)
	var chroma := Color.from_hsv(tint.h, maxf(tint.s, 0.40), tint.v)
	var hue := _paint(chroma, 0.88)
	var hot := _paint(tint.lightened(0.58), 0.98)
	var outer := _piece(root, "ImpactRing", _torus(radius, 0.068), hue)
	var inner := _piece(root, "InnerPulse", _torus(radius * 0.72, 0.050), hot)
	inner.position.y = 0.045
	var sparks := _piece(root, "ImpactSparks", _sparks(radius), hot)
	sparks.rotation.y = radius * 3.65
	outer.scale = Vector3(0.75, 0.73, 0.75)
	inner.scale = Vector3(0.46, 0.65, 0.46)
	var tween := root.create_tween().set_parallel()
	tween.tween_property(outer, "scale", Vector3(1.25, 1.0, 1.25), 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(inner, "scale", Vector3(1.35, 0.66, 1.35), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(sparks, "scale", Vector3(1.50, 1.20, 1.50), 0.43)
	tween.tween_property(sparks, "position:y", 0.55, 0.43)
	tween.tween_property(hot, "albedo_color:a", 0.0, 0.42)
	tween.tween_property(hue, "albedo_color:a", 0.0, 0.39).set_delay(0.11)
	tween.chain().tween_callback(root.queue_free)

static func _torus(radius: float, thickness: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * (1.0 - thickness)
	mesh.rings = 44
	mesh.ring_segments = 6
	return mesh

static func _sparks(radius: float) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 11:
		var angle := index * 2.399963
		var radial := Vector3(sin(angle), 0, cos(angle))
		var side := radial.cross(Vector3.UP)
		var base := radial * minf(radius, 2.4) * (0.18 + 0.062 * index)
		var size := 0.037 + 0.008 * (index % 3)
		var tip := base + radial * 0.17 + Vector3.UP * (0.19 + 0.095 * (index % 4))
		mesh.surface_add_vertex(base - side * size)
		mesh.surface_add_vertex(base + side * size)
		mesh.surface_add_vertex(tip)
		mesh.surface_add_vertex(base - radial * size)
		mesh.surface_add_vertex(base + radial * size)
		mesh.surface_add_vertex(tip)
	mesh.surface_end()
	return mesh

static func _piece(parent: Node3D, label: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

static func _fan_leaf() -> ImmediateMesh:
	if _leaf_mesh == null:
		_leaf_mesh = ImmediateMesh.new()
		_leaf_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var rim := PackedVector3Array([Vector3(-0.74,0.52,0), Vector3(-0.68,0.84,0), Vector3(-0.31,1.0,0), Vector3(0,0.79,0), Vector3(0.31,1.0,0), Vector3(0.68,0.84,0), Vector3(0.74,0.52,0)])
		for i in range(rim.size() - 1):
			_leaf_mesh.surface_add_vertex(Vector3.ZERO)
			_leaf_mesh.surface_add_vertex(rim[i])
			_leaf_mesh.surface_add_vertex(rim[i+1])
		_leaf_mesh.surface_end()
	return _leaf_mesh

static func _paint(color: Color, opacity: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color, opacity)
	return material
