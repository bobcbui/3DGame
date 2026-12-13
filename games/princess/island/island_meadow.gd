extends RefCounted
## Each clump grows normal to the same triangle field the player walks on.
## The painterly gradient and wind use the same coordinates across tile seams.
const Terrain := preload("res://games/princess/island/island_terrain.gd")
const Paint := preload("res://games/princess/island/island_meadow.gdshader")
const TILE := 8
const ROW := 38

static func populate(parent: Node3D, terrain: Terrain, clearings: Array[Vector3]) -> ShaderMaterial:
	var root := Node3D.new()
	root.name = "IslandMeadow"
	parent.add_child(root)
	var mat := ShaderMaterial.new()
	mat.shader = Paint
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.seed_value ^ 81231
	var tuft := _blades(rng)
	var flowers := _daisy()
	_plant_garden(root,rng,tuft,flowers,mat)
	for patch: Dictionary in scatter(terrain,clearings):
		_batch(root, patch.title, patch.frames, patch.shades, flowers if patch.title == "Daisies" else tuft, mat)
	return mat

# The courtyard sits on its own slab. Keep flowers off the path, door swing
# and residents, and reuse the island clumps and wind for the window boxes.
static func _plant_garden(root: Node3D, rng: RandomNumberGenerator, tuft: Mesh, flowers: Mesh, mat: ShaderMaterial) -> void:
	var stems: Array[Transform3D] = []
	var blades := PackedColorArray()
	var blooms: Array[Transform3D] = []
	var petals := PackedColorArray()
	for side: float in [-1,1]:
		for i in 340:
			var window := i<50 or i>=280
			var spot := Vector3(side*rng.randf_range(2.23,6.12),0,rng.randf_range(-2.04,2.20))
			if window:
				spot = Vector3(side*rng.randf_range(2.15,3.69),1.18,Terrain.HOUSE.end.y+rng.randf_range(.34,.55))
			if i>=280:
				spot.y = 4.564
				spot.z = Terrain.HOUSE.end.y+rng.randf_range(1.39,1.57)
			spot.y += Terrain.GATE_SILL
			var size := rng.randf_range(.48,.85) if window else rng.randf_range(.75,1.27)
			var frame := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),spot)
			stems.append(frame)
			blades.append(Color(.29+rng.randf()*.42,rng.randf(),0,0))
			if window or rng.randf()<.29:
				blooms.append(frame.scaled_local(Vector3(1.34,1.32,1.34)))
				petals.append(Color(.52,rng.randf(),1.0,rng.randf()))
	_batch(root,"Garden",stems,blades,tuft,mat)
	_batch(root,"WindowAndBorderFlowers",blooms,petals,flowers,mat)

static func scatter(terrain: Terrain, clearings: Array[Vector3]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.seed_value ^ 44218
	var swath := FastNoiseLite.new()
	swath.seed = terrain.seed_value ^ 7161
	swath.frequency = 0.43
	swath.fractal_octaves = 2
	var blooms: Array[Transform3D] = []
	var petals := PackedColorArray()
	for tz in range(-4, 4):
		for tx in range(-4, 4):
			var bunches: Array[Transform3D] = []
			var shades := PackedColorArray()
			var patches: Array[Vector3] = []
			var center := Vector2(tx + 0.5, tz + 0.5) * TILE
			for disk in clearings:
				if center.distance_to(Vector2(disk.x, disk.y)) < TILE * 0.71 + disk.z:
					patches.append(disk)
			for row in ROW:
				for col in ROW:
					var x := TILE * (tx + (col + rng.randf()) / ROW)
					var z := TILE * (tz + (row + rng.randf()) / ROW)
					var y := terrain.height_at(x, z)
					if y < 0.49 or Terrain.courtyard_distance(x, z) < 0.0: continue
					var up := terrain.normal_at(x, z)
					var trail := Terrain.path_distance(x, z)
					if up.y < 0.74 or trail < -0.08: continue
					var patch := swath.get_noise_2d(x,z)
					var margin := smoothstep(-0.12, 0.48, minf(y-0.55, trail + patch * 0.26))
					margin *= smoothstep(0.73, 0.86, up.y)
					if rng.randf() > margin * 1.9 or _inside(patches, x, z): continue
					var growth := (0.93 + patch * 0.61) * rng.randf_range(0.63, 1.36) * lerpf(0.36, 1.0, margin)
					var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf_range(0, TAU))
					var frame := Transform3D(basis.scaled_local(Vector3(1, growth, 1)), Vector3(x,y,z))
					bunches.append(frame)
					shades.append(Color(terrain.meadow_at(x,z), rng.randf(), 0, 0))
					if patch > 0.3 and rng.randf() < 0.22 + patch * 0.36 and margin > 0.8:
						var size := rng.randf_range(0.65, 1.2)
						blooms.append(frame.scaled_local(Vector3(size, 1.05, size)))
						petals.append(Color(terrain.meadow_at(x,z), rng.randf(), 1.0,
								0.5 + swath.get_noise_2d(x * 0.33, z * 0.33)))
			if not bunches.is_empty():
				result.append({"title":"Grass_%d_%d" % [tx,tz], "frames":bunches, "shades":shades})
	result.append({"title":"Daisies", "frames":blooms, "shades":petals})
	return result

static func _inside(disks: Array[Vector3], x: float, z: float) -> bool:
	for disk in disks:
		if Vector2(x - disk.x, z - disk.y).length_squared() < disk.z * disk.z: return true
	return false

static func _batch(parent: Node3D, title: String, frames: Array[Transform3D], colors: PackedColorArray,
		mesh: Mesh, mat: ShaderMaterial) -> void:
	if frames.is_empty(): return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = frames.size()
	for i in frames.size():
		batch.set_instance_transform(i, frames[i])
		batch.set_instance_custom_data(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 0.32
	node.visibility_range_end = 38.0 if title != "Daisies" else 62.0
	parent.add_child(node)

static func _point(st: SurfaceTool, pos: Vector3, t: float, kind := 0.0) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(kind, t))
	st.add_vertex(pos)

static func _blades(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var lean := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var edge := lean.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.7,0.7)) * rng.randf_range(0.014,0.027)
		var root := lean * rng.randf_range(0.012,0.126) - Vector3.UP * 0.032
		var high := Vector3.UP * rng.randf_range(0.17,0.38)
		var bend := lean * rng.randf_range(0.03,0.13)
		var mid := root + high * 0.55 + bend * 0.25
		_point(st,root-edge,0.0)
		_point(st,root+edge,0.0)
		_point(st,mid-edge*0.63,0.55)
		_point(st,mid+edge*0.63,0.55)
		_point(st,root+high+bend,1.0)
		for j: int in [0,1,2,2,1,3,2,3,4]: st.add_index(i*5+j)
	return st.commit()

static func _daisy() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var head := Vector3(0.052,0.33,0.012)
	for edge: Vector3 in [Vector3.RIGHT*0.006, Vector3.BACK*0.006]:
		for pos: Vector3 in [-edge,edge,head-edge,head-edge,edge,head+edge]:
			_point(st,pos,pos.y/head.y)
	var up := Vector3(0.42,0.80,0.43).normalized()
	for i in 7:
		var d := up.cross(Vector3.RIGHT).normalized().rotated(up, i*TAU/7)
		var w := d.cross(up)*0.019
		var tip := head+d*0.061+up*0.011
		var mid := head+d*0.032
		for p: Vector3 in [head,mid-w,tip,tip,mid+w,head]: _point(st,p,1.0,1.0)
		for p: Vector3 in [head+up*0.019,head+d*0.017,head+d.rotated(up,TAU/7)*0.017]:
			_point(st,p,1.0,2.0)
	return st.commit()
