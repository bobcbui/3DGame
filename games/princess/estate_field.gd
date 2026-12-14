extends RefCounted
## Estate-specific planting. Keep the original positions, names and units of
## the world survey. Other games still use their own field library directly.

const Source := preload("res://games/cultivation/cultivation_field_models.gd")
const Grove := preload("res://games/princess/island/island_grove.gd")
const Meadow := preload("res://games/princess/island/island_meadow.gd")
const Geo := preload("res://games/princess/estate_survey.gd")
const Model := Source.Model
const VARIANTS := Source.VARIANTS
const SPECIES := {Model.BROADLEAF:"oak",Model.PINE:"pine",Model.WILLOW:"willow"}
const CELL := 72.0
const DISTANT := &"distant_forest"
const COVER := &"estate_ground_cover"
const TIMBER := &"estate_timber"
static var _forest_meshes := {}
static var _near_paints:Array[ShaderMaterial]=[]
static var _subject_view:=Vector2.ZERO

# Project the actual pivot. The character can be on either side of centre
# after changing the shoulder offset, zooming or passing a camera obstacle.
static func frame_actor(pivot:Vector3=Vector3.ZERO) -> void:
	var depth:=maxf(0.,-pivot.z)
	var projected:=Vector2(clampf(pivot.x/maxf(depth,.25),-1.,1.),depth) if depth>0. else Vector2.ZERO
	if projected==_subject_view: return
	if depth>0. and _subject_view.y>0. and absf(_subject_view.y-depth)<.035 and absf(_subject_view.x-projected.x)<.008: return
	_subject_view=projected
	for paint in _near_paints: paint.set_shader_parameter("subject_view",projected)

static var _tufts: Dictionary[int,ArrayMesh] = {}
static var _daisy: ArrayMesh

static func stone_placement(point: Vector2, height: float, normal: Vector3, yaw: float, size: float) -> Transform3D:
	return Source.stone_placement(point,height,normal,yaw,size)

static func batch_mesh(parent: Node3D, title: String, mesh: Mesh, frames: Array[Transform3D],
		reach: float, paint: Material = null) -> void:
	Source.batch_mesh(parent,title,mesh,frames,reach,paint)

static func batch(parent: Node3D, model: int, frames: Array[Transform3D], variation := 0, sight := 44.0) -> void:
	if frames.is_empty(): return
	if SPECIES.has(model):
		forest(parent,Source.NAMES[model],SPECIES[model],frames,sight)
	elif model in [Model.GRASS,Model.FLOWERS]:
		_ground_cover(parent,model,frames,variation,sight)
	else:
		Source.batch(parent,model,frames,variation,sight)

static func _mesh(kind: String, far: bool, tint: Vector3, fill: float) -> ArrayMesh:
	var key := [kind,far,tint,fill]
	if _forest_meshes.has(key): return _forest_meshes[key]
	var parts := Grove.species(kind)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Estate_%s_%s" % [kind, "far" if far else "near"]
	# Share the same instance buffer for the bark, crown and small leaves.
	# Only the near mesh includes cutout leaves. Never mutate the island's paints.
	for layer: String in (["trunk_far","crown_far"] if far else ["trunk","crown","sprigs"]):
		var src: ArrayMesh = parts[layer]
		if src == null: continue
		var paint: ShaderMaterial = parts.bark
		if not layer.begins_with("trunk"):
			paint = parts.tips if layer == "sprigs" else parts.leaves
		if not far or tint != Vector3.ONE or fill != 0.0:
			paint = paint.duplicate() as ShaderMaterial
			if not layer.begins_with("trunk"):
				paint.set_shader_parameter("canopy_tint",tint)
				paint.set_shader_parameter("canopy_fill",fill)
			if not far:
				paint.set_shader_parameter("subject_view",_subject_view)
				_near_paints.append(paint)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count()-1,paint)
	_forest_meshes[key] = mesh
	return mesh

static func _batch_node(parent: Node3D, label: String, mesh: Mesh, transforms: Array,
		limit: float, colors := PackedColorArray()) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = not colors.is_empty()
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
		if batch.use_custom_data: batch.set_instance_custom_data(i,colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.visibility_range_end = limit
	node.extra_cull_margin = 0.45
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node,true)
	return node

static func forest(parent: Node3D, label: String, kind: String, frames: Array[Transform3D],
		reach: float, tint := Vector3.ONE, fill := 0.0) -> void:
	if frames.is_empty(): return
	var owner: Node = parent
	while owner != null and not owner.has_meta(TIMBER): owner = owner.get_parent()
	var timber = owner.get_meta(TIMBER) if owner != null and kind != "bush" else null
	var distant := parent.has_meta(DISTANT)
	var near_mesh := null if distant else _mesh(kind,false,tint,fill)
	var far_mesh := _mesh(kind,true,tint,fill)
	var groups := {}
	var natural := Grove.species(kind)
	# Keep the established canopy clearance and height for each tree family.
	var fit := Vector3(1.18,5.3/natural.height,1.18)
	if kind == "bush": fit = Vector3.ONE
	elif kind in ["pine","cedar"]: fit = Vector3(1.10,5.65/natural.height,1.10)
	elif kind == "willow": fit = Vector3(1.07,5.78/natural.height,1.07)
	for stamp in frames:
		var cell := Vector2i.ZERO if distant else Vector2i(floori(stamp.origin.x/CELL),floori(stamp.origin.z/CELL))
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(stamp.scaled_local(fit))
	for group: Array in groups.values():
		if distant:
			var skyline := _batch_node(parent,label+"Distant",far_mesh,group,reach)
			if timber: timber.register_batch(kind,group,skyline)
			continue
		var near := _batch_node(parent,label,near_mesh,group,reach)
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Both tiers get the same box, hence the same distance origin even if
		# a willow's hanging sprays extend beyond the simplified silhouette.
		var bounds: AABB = group.front() * near_mesh.get_aabb()
		for transform: Transform3D in group:
			bounds = bounds.merge(transform*near_mesh.get_aabb())
		near.custom_aabb = bounds
		var cut := (.5*bounds.size.length()) + (23.0 if kind == "bush" else 52.0)
		var far: MultiMeshInstance3D
		if reach > cut+6.0:
			far = _batch_node(parent,label+"Distant",far_mesh,group,reach)
			far.custom_aabb = bounds
			far.visibility_range_begin = cut
			near.visibility_range_end = cut
		if timber: timber.register_batch(kind,group,near,far)

## Separate each viewport's live footprints from the shared mesh templates.
static func cover_paint() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Meadow.Paint
	paint.set_shader_parameter("fade_range",Vector2(33,62))
	paint.set_shader_parameter("horizontal_press",true)
	return paint

static func _ground_cover(parent: Node3D, model: int, frames: Array[Transform3D], variation: int, reach: float) -> void:
	var bloom := model == Model.FLOWERS
	if bloom and _daisy == null: _daisy = Meadow._daisy()
	if not bloom and not _tufts.has(variation):
		var rng := RandomNumberGenerator.new()
		rng.seed = 88415 + variation
		_tufts[variation] = Meadow._blades(rng)
	var mesh: ArrayMesh = _daisy if bloom else _tufts[variation]
	var owner: Node = parent
	while owner != null and not owner.has_meta(COVER): owner = owner.get_parent()
	var mat := owner.get_meta(COVER) as ShaderMaterial if owner != null else cover_paint()
	var groups := {}
	for transform in frames:
		var cell := Vector2i(floori(transform.origin.x/48.),floori(transform.origin.z/48.))
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(transform)
	for group: Array in groups.values():
		var colors := PackedColorArray()
		for stamp: Transform3D in group:
			var v := posmod(hash(stamp.origin),65536)/65536.0
			var sun := .49 + .16*sin(stamp.origin.x*.45+stamp.origin.z*.34)
			colors.append(Color(sun,v,0.0,[.49,.26,.78][posmod(variation,3)]))
		var node := _batch_node(parent,Source.NAMES[model],mesh,group,minf(reach,98.0),colors)
		node.material_override = mat

## Grow irregular groups of shrubs along tree roots and stones. They have
## no collision. The caller's exclusion function knows the local path network.
static func understory(parent: Node3D, sources: Array[Transform3D], offset: Vector2, clear: Callable) -> void:
	var bushes: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	for stamp in sources:
		var anchor := offset+Vector2(stamp.origin.x,stamp.origin.z)
		rng.seed = hash(Vector3i(roundi(anchor.x*10),roundi(anchor.y*10),Geo.SEED))
		if rng.randf() > .61: continue
		var angle := rng.randf()*TAU
		var spread := clampf(stamp.basis.x.length(),.85,2.0)
		for i in rng.randi_range(1,3):
			var pos := anchor+Vector2.from_angle(angle+i*.71)*spread*rng.randf_range(.84,1.54)
			if Geo.on_yunlan(pos) or not clear.call(pos): continue
			var h := Geo.floor_at(pos)
			if h < Geo.LAKE_LEVEL+.48 or absf(h-stamp.origin.y)>1.25: continue
			var normal := Geo.floor_normal(pos)
			if normal.y < .82: continue
			var size := rng.randf_range(.58,1.36)
			var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf()*TAU)
			var local := pos-offset
			bushes.append(Transform3D(basis.scaled_local(Vector3(size,size*rng.randf_range(.81,1.21),size)),
					Vector3(local.x,h-.04,local.y)))
	forest(parent,"Understory","bush",bushes,108.0)
