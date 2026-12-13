extends RefCounted
## Keep the landmark's silhouette, pivots and solid trunk. Use the island's
## canopy paint only on foliage. The original GLBs remain shared with other games.

const Landmark := preload("res://scripts/landmark.gd")
const Grove := preload("res://games/princess/island/island_grove.gd")

const WAYMARKER := preload("res://games/princess/assets/atlas_highland_waymarker.glb")
# One world unit is one metre. Use the wall line, not the overhanging roof,
# for collisions. Local dimensions follow the Blender building recipes.
const SHELLS := {
	"atlas_country_tall_cottage": Vector3(8.85, 5.50, 6.08),
	"atlas_country_farmhouse": Vector3(10.50, 3.15, 5.69),
	"atlas_highland_pasture_hut": Vector3(9.18, 3.12, 6.04),
	"atlas_winter_watchhouse": Vector3(7.62, 4.21, 5.50),
	"atlas_winter_cottage": Vector3(5.52, 4.21, 4.75),
}
const MIN_DOOR := 2.32
const TOWN_SCALE := MIN_DOOR / 2.18

const TREES := {
	"lakeside_round_oak":"oak", "atlas_reading_court_shade_oak":"oak",
	"atlas_moonbridge_terrace_oak":"oak", "atlas_lantern_lane_oak":"oak",
	"atlas_woodland_ancient_oak":"oak", "atlas_country_pear_blossom":"oak",
	"atlas_woodland_birch":"willow", "atlas_wetlands_cypress":"autumn",
	"atlas_workshop_autumn_maple":"autumn", "maple":"autumn",
	"atlas_winter_snow_fir":"cedar", "atlas_frontier_oasis_palm":"willow",
	"lakeside_palm":"willow", "lakeside_cherry":"oak", "yunling_cherry":"cherry",
	"field_browsed_bush":"bush"
}
const FOLIAGE := [
	"Oak crown vertex", "Oak foliage", "Sunlit orchard oak", "Oak leaf spring",
	"Moonbridge oak foliage", "Layered leaf of the market oak", "Birch leaf",
	"Swamp cypress needles", "Sunset maple foliage", "Alpine fir needles",
	"Oasis palm feather", "Laurel sunlit", "Boxwood leaf", "Sakura leaf",
	"Bramble", "Young bramble"
]
const FRINGE := ["lakeside_round_oak","lakeside_cherry","maple","yunling_cherry","field_browsed_bush"]
static var _trees: Dictionary[Mesh, Dictionary] = {}

static func place(parent: Node3D, asset: PackedScene, point: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	var model := Landmark.place(parent,asset,point,yaw,size)
	var key := asset.resource_path.get_file().get_basename()
	if not TREES.has(key):
		preload("res://games/princess/estate_threshold.gd").mark(model,key)
		return model
	var parts := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D: parts.append(model)
	for part: MeshInstance3D in parts:
		part.mesh = dress(part,asset,part.mesh,[Transform3D.IDENTITY])
	return model

static func building(world, parent: Node3D, asset: PackedScene, ground: Vector3, yaw: float, size: float) -> Node3D:
	var key := asset.resource_path.get_file().get_basename()
	var closed := SHELLS.has(key)
	# The old scenic miniatures shared the same 2.22 m doorway as the full
	# houses. Keep taller lots, and sink only the actual plinth into the soil.
	var factor := maxf(size, (MIN_DOOR + .04) / 2.22 if closed else 1.0)
	var footing := .20 if key.begins_with("atlas_winter_") else .04
	var home := place(parent, asset, ground - Vector3.UP * footing * factor, yaw, factor)
	if closed:
		var walls: Vector3 = SHELLS[key]
		world.solid(home, Vector3.UP * walls.y * .5, walls)
	elif key == "atlas_country_open_shed":
		world.solid(home, Vector3(0,1.33,-2.15), Vector3(7.4,2.78,.60))
		world.solid(home, Vector3(-3.59,1.33,0), Vector3(.53,2.78,4.35))
		for x in [-3.59,-1.14,1.26,3.56]:
			world.solid(home, Vector3(x,1.50,2.14), Vector3(.29,2.99,.31))
	else:
		assert(key in ["atlas_wetlands_pavilion", "atlas_highland_lookout"])
		var span := Vector2(2.43,1.94) if key == "atlas_wetlands_pavilion" else Vector2(2.92,1.84)
		for x in [-span.x,span.x]:
			for z in [-span.y,span.y]:
				world.solid(home, Vector3(x,1.85,z), Vector3(.49,3.78,.49))
	return home

static func waymarker(world, parent: Node3D, ground: Vector3, yaw: float, title: String, tint: Color, reach: float) -> Label3D:
	# Arrow underside 2.21 m, crown 2.85 m. Anchor the label to the post
	# so its clearance stays the same in every district, including ruins.
	var post := place(parent, WAYMARKER, ground - Vector3.UP * .03, yaw, 1.10)
	world.solid(post, Vector3.UP * .217, Vector3(.62,.44,.53))
	world.solid(post, Vector3.UP * 1.51, Vector3(.18,2.18,.16))
	return world._placard(parent, title, post.position + Vector3.UP * (2.62 * post.scale.y + .32), tint, reach)

static func dress(parent: Node3D, asset: PackedScene, mesh: Mesh, frames: Array[Transform3D]) -> Mesh:
	var key := asset.resource_path.get_file().get_basename()
	if not TREES.has(key): return mesh
	if not _trees.has(mesh): _trees[mesh] = _prepare(mesh,key)
	var tree := _trees[mesh]
	if tree.has("fringe"):
		# No additional shadows or distant polygons. The same 12 m cells and
		# close-range culling as the island also work for long orchard rows.
		Grove._batch(parent,"LeafTips",frames,tree.fringe,tree.tips,false)
	return tree.mesh

static func _prepare(source: Mesh, key: String) -> Dictionary:
	var kind: String = TREES[key]
	var paint := Grove.species(kind).leaves.duplicate() as ShaderMaterial
	var height := source.get_aabb().end.y
	# In these GLBs heights range from a 68 cm shrub to a 14 m cypress.
	var band := Vector2(.39,.98)*height
	if kind=="bush": band = Vector2.ONE*Grove.BUSH_SINK+band/Grove.BUSH_SCALE
	paint.set_shader_parameter("light_band",band)
	paint.set_shader_parameter("snow",false) # The winter fir has separate snow caps.
	var tree := {"mesh":source}
	var leaves: Array[int] = []
	for i in source.get_surface_count():
		var original := source.surface_get_material(i)
		if original==null: continue
		# Keep the authored petals. Fade them at the same distance as the
		# leaves, otherwise individual flowers can fill the entire view.
		if original is BaseMaterial3D and original.resource_name.to_lower().contains("petal"):
			if tree.mesh == source: tree.mesh = source.duplicate()
			var blossom := original.duplicate() as BaseMaterial3D
			blossom.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			blossom.distance_fade_min_distance = .95
			blossom.distance_fade_max_distance = 1.85
			tree.mesh.surface_set_material(i,blossom)
			continue
		for prefix: String in FOLIAGE:
			if not original.resource_name.begins_with(prefix): continue
			if tree.mesh == source: tree.mesh = source.duplicate()
			tree.mesh.surface_set_material(i,paint)
			leaves.append(i)
			break
	if key in FRINGE:
		var anchors := _anchors(source,key,leaves)
		if anchors!=null:
			var tips := paint.duplicate() as ShaderMaterial
			tips.set_shader_parameter("sprigs",true)
			tree.tips = tips
			tree.fringe = Grove._sprigs(anchors,kind)
	return tree

static func _anchors(mesh: Mesh, key: String, leaves: Array[int]) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	# Two older trees paint branches, leaves and flowers in one vertex-colour
	# surface. Grow only from the coloured sprays, leaving that surface intact.
	var painted := key=="yunling_cherry" or key=="maple"
	if painted: leaves = [0]
	for surface in leaves:
		var data := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		if not painted:
			points.append_array(vertices)
			normals.append_array(directions)
			continue
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
		for i in range(0,vertices.size(),3):
			if vertices[i].y < 3.1: continue
			var c := colors[i]
			if key=="maple" and c.r < 1.8*c.g: continue
			if key=="yunling_cherry" and c.b < 1.1*c.g: continue
			points.append(vertices[i])
			normals.append(directions[i])
	if points.is_empty(): return null
	var anchors := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	anchors.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS,arrays)
	return anchors
