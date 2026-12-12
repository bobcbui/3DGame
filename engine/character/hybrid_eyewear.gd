extends RefCounted
## Closed swept rims, bridge, pad supports and ear hooks in head-local metres.
## Fit to the morphed facial envelope without changing the accessory library.

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const RING := 8
static var _frames: Dictionary = {}
static var _finish: StandardMaterial3D
var _vertex_count := 0

static func fit(rig: MorphAvatar) -> void:
	var holder := rig.wardrobe_nodes.get("glasses") as BoneAttachment3D
	if not is_instance_valid(holder): return
	var id: String = holder.get_meta("item_id")
	if not id in ["square_ink", "round_gold", "oval_teal"]: return
	var frame := holder.get_child(0) as MeshInstance3D
	var rest := rig.skeleton.get_bone_global_rest(holder.bone_idx)
	var face := rig.headwear.face_bounds()
	var eye_height: float = rig.eye_y - rest.origin.y + (rig.settings.eye_height - 50.0) * 0.00014
	var eye_x := rig.eye_x + (float(rig.settings.eye_space) - 50.0) * 0.00015
	var half_width := clampf(face.size.x * 0.5, 0.081, 0.127)
	var stand_off := rest.origin.z - face.position.z + 0.003
	var lens_x := clampf(eye_x * 0.55 + half_width * 0.23, half_width * 0.43, half_width * 0.51)
	var key := [id, half_width, lens_x, stand_off, rig.settings.eye_size]
	if not _frames.has(key):
		if _frames.size() >= 24: _frames.erase(_frames.keys()[0])
		_frames[key] = new()._build(id, half_width, lens_x, stand_off, rig.settings.eye_size)
	frame.mesh = _frames[key]
	frame.transform = Transform3D(rest.basis.inverse(), rest.basis.inverse() * Vector3.UP * eye_height)

func _build(id: String, half_width: float, lens_x: float, depth: float, eye_size: float) -> ArrayMesh:
	var palette := Wardrobe.item("glasses", id)
	var metal: Color = palette[2]
	var accent: Color = palette[3]
	var square := id == "square_ink"
	var radius := 0.00235 if square else 0.00165
	var width := minf(lens_x - 0.008, 0.034 + 0.000063 * eye_size)
	var height := width * (0.78 if square else 0.75 if id == "oval_teal" else 0.98)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bridge := lens_x - width
	for side: float in [-1.0, 1.0]:
		var outline := PackedVector3Array()
		for i in 64:
			var t := TAU * i / 64.0
			var p := Vector2(cos(t), sin(t))
			if square:
				p = Vector2(signf(p.x) * pow(absf(p.x), 0.52), signf(p.y) * pow(absf(p.y), 0.52))
			var x := lens_x + p.x * width
			outline.append(Vector3(side*x, height*p.y, -depth + 1.75*x*x))
		_tube(surface, outline, radius, metal, Vector3.FORWARD, true)
		var hinge := outline[0]
		var temple := Vector3(side * (half_width + 0.003), 0.004, -0.074)
		var ear := Vector3(side * (half_width - 0.004), 0.009, 0.006)
		var hook := ear + Vector3(-side*0.004, -0.015, 0.023)
		_tube(surface, [hinge, hinge + Vector3(side*0.006,0,0.001), temple, ear, hook], radius, metal, Vector3.UP)
		_tube(surface, [hinge, hinge + Vector3(side*0.0055,0,0.001)], radius*1.34, accent, Vector3.UP)
		var pad := Vector3(side * (bridge + 0.001), -0.006, -depth + 0.014)
		_tube(surface, [Vector3(side * bridge, 0,-depth), pad], 0.0009, metal, Vector3.UP)
		_tube(surface, [pad + Vector3.DOWN*0.003, pad + Vector3.UP*0.003], 0.0023, accent, Vector3.FORWARD)
	var arch := PackedVector3Array()
	for i in 13:
		var t := i / 6.0 - 1.0
		arch.append(Vector3(t * (bridge + 0.001), 0.010 - 0.005*t*t, -depth - 0.002*(1.0-t*t)))
	_tube(surface, arch, radius, metal, Vector3.FORWARD)
	if not _finish:
		_finish = StandardMaterial3D.new()
		_finish.vertex_color_use_as_albedo = true
		_finish.vertex_color_is_srgb = true
		_finish.metallic = 0.19
		_finish.roughness = 0.30
	surface.set_material(_finish)
	return surface.commit()

func _tube(surface: SurfaceTool, points, radius: float, tint: Color, guide: Vector3, closed := false) -> void:
	var count: int = points.size()
	var start := _vertex_count
	_vertex_count += count * RING
	for i in count:
		var prev: Vector3 = points[posmod(i - 1, count) if closed else maxi(i - 1, 0)]
		var after: Vector3 = points[(i + 1) % count if closed else mini(i + 1, count - 1)]
		var tangent := (after - prev).normalized()
		var up := guide.slide(tangent).normalized()
		var right := tangent.cross(up)
		for j in RING:
			var angle := TAU * j / RING
			var normal := up * cos(angle) + right * sin(angle)
			surface.set_color(tint)
			surface.set_normal(normal)
			surface.add_vertex(points[i] + normal * radius)
	for i in (count if closed else count - 1):
		var a := start + i * RING
		var b := start + ((i + 1) % count) * RING
		for j in RING:
			var k := (j+1) % RING
			for index in [a+j, b+j, b+k, a+j, b+k, a+k]: surface.add_index(index)
	if not closed:
		var end := start + (count - 1) * RING
		for i in range(1, RING - 1):
			for index in [start, start+i, start+i+1, end, end+i+1, end+i]: surface.add_index(index)
