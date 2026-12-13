extends MultiMeshInstance3D
## Two reusable layers follow the player. Each instance covers one pair of
## terrain triangles and shares the same sampled heights and clearances.

const Geo := preload("res://games/princess/estate_survey.gd")
const Lake := preload("res://games/princess/estate_lakefront.gd")
const Woodland := preload("res://games/princess/estate_woodland.gd")
const Country := preload("res://games/princess/estate_country.gd")
const Wetlands := preload("res://games/princess/estate_wetlands.gd")
const Coast := preload("res://games/princess/estate_coast.gd")
const Winter := preload("res://games/princess/estate_winter.gd")
const Frontier := preload("res://games/princess/estate_frontier.gd")
const Island := preload("res://games/princess/island/island_meadow.gd")
const RADIUS := 8
const NEAR_RADIUS := 3
const UNDERSTORY_ROWS := 10
const DENSE_ROWS := 16
const BLOOM_ROWS := 5

var _center := Vector2i.MAX
var _corners: Dictionary[Vector2i,Vector2] = {}
var _samples: Dictionary[Vector2i,Array] = {}
var _detail := MultiMeshInstance3D.new()
var _paint := ShaderMaterial.new()

func _init() -> void:
	name = "MeadowBlades"
	_detail.name = "FloweringGrass"
	add_child(_detail)
	_paint.shader = preload("res://games/princess/assets/meadow_blades.gdshader")
	_paint.set_shader_parameter("cell_width",Geo.CELL)
	_prepare(self,RADIUS)
	_prepare(_detail,NEAR_RADIUS)

func _prepare(node: MultiMeshInstance3D, radius: int) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 3.0
	node.material_override = _paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = _patch(node == _detail)
	batch.instance_count = (radius*2+1)*(radius*2+1)
	batch.visible_instance_count = 0
	node.multimesh = batch

# Several curved paths are narrower than a terrain cell. A one-metre
# distance mask lets individual grass roots follow their edges between the
# four samples used for soil and slope. Roads are fixed for the whole session.
static func road_mask(segments: Array, bounds: Rect2) -> Image:
	var data := Image.create(int(bounds.size.x),int(bounds.size.y),false,Image.FORMAT_R8)
	for segment: Dictionary in segments:
		var a: Vector2 = segment.a-bounds.position
		var b: Vector2 = segment.b-bounds.position
		var half_width := float(segment.width)*.5
		var margin := Vector2.ONE*(half_width+1.25)
		var first := Vector2i((a.min(b)-margin).floor().max(Vector2.ZERO))
		var last := Vector2i((a.max(b)+margin).ceil().min(bounds.size))
		for y in range(first.y,last.y):
			for x in range(first.x,last.x):
				var p := Vector2(x+.5,y+.5)
				var edge := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))-half_width
				var blocked := clampf(.63-edge*.5,0.,1.)
				if blocked > data.get_pixel(x,y).r:
					data.set_pixel(x,y,Color(blocked,0.,0.))
	return data

func set_roads(segments: Array) -> void:
	var bounds := Geo.GROUNDS
	_paint.set_shader_parameter("road_bounds",Vector4(bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y))
	_paint.set_shader_parameter("roads",ImageTexture.create_from_image(road_mask(segments,bounds)))
	_corners.clear()
	_center = Vector2i.MAX

func reset_world() -> void:
	_center = Vector2i.MAX
	_samples.clear()
	_corners.clear()


func follow(point: Vector2, tiles: Dictionary, tile_width: int, steps: int) -> void:
	_paint.set_shader_parameter("footsteps",point)
	var at := Vector2i((point/Geo.CELL).floor())
	if _center == at: return
	var start := at - Vector2i.ONE * RADIUS
	var last := at + Vector2i.ONE * (RADIUS+1)
	var first_tile := Vector2i((Vector2(start)*Geo.CELL/tile_width).floor())
	var last_tile := Vector2i((Vector2(last)*Geo.CELL/tile_width).floor())
	for key: Vector2i in _samples.keys():
		if key.x < first_tile.x or key.y < first_tile.y or key.x > last_tile.x or key.y > last_tile.y:
			_samples.erase(key)
	# Only read the few nearby meshes when first crossing a tile edge.
	for z in range(first_tile.y,last_tile.y+1):
		for x in range(first_tile.x,last_tile.x+1):
			var key := Vector2i(x,z)
			if _samples.has(key): continue
			var tile: MeshInstance3D = tiles.get(key)
			if tile == null or tile.has_meta(&"skyline_grid"):
				multimesh.visible_instance_count = 0
				_detail.multimesh.visible_instance_count = 0
				_center = Vector2i.MAX
				return
			_samples[key] = tile.mesh.surface_get_arrays(0)
	var world := get_parent()
	while world != null and not world.has_method("_meadow_point_open"):
		world = world.get_parent()
	var active: Dictionary[Vector2i,Vector2] = {}
	for z in range(start.y,last.y+1):
		for x in range(start.x,last.x+1):
			var corner := Vector2i(x,z)
			if _corners.has(corner):
				active[corner] = _corners[corner]
				continue
			var p := Vector2(corner) * Geo.CELL
			var tile := Vector2i((p/tile_width).floor())
			var arrays := _samples[tile]
			var index := posmod(z,steps)*(steps+1)+posmod(x,steps)
			var height: float = arrays[Mesh.ARRAY_VERTEX][index].y
			var tint: Color = arrays[Mesh.ARRAY_COLOR][index]
			var roads: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][index]
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][index]
			# Yellow pasture can carry shorter shoots. Leave grey scree, blue
			# riverbeds, snow and red canyon terrain clear.
			var cover := smoothstep(-.041,.069,tint.g-tint.r) * smoothstep(.014,.072,tint.g-tint.b)
			cover *= smoothstep(.78,.94,normal.y)
			# Low road weights are meadow shoulders, not bare pavement.
			cover *= 1.0-smoothstep(.18,.54,roads.x)
			if cover > 0.0 and (roads.y>.08 or not _open(world,p,height,tint.a)):
				cover = 0.0
			active[corner] = Vector2(height,cover)
	_corners = active
	_center = at
	var count := 0
	var detail_count := 0
	for z in range(start.y,last.y):
		for x in range(start.x,last.x):
			var cell := Vector2i(x,z)
			var delta := cell-at
			# Trim the corners, leaving room for the player's movement within a cell.
			var nearest := (delta.abs()-Vector2i.ONE).max(Vector2i.ZERO)
			if nearest.length_squared() >= RADIUS*RADIUS: continue
			var a := active[cell]
			var b := active[cell+Vector2i.RIGHT]
			var c := active[cell+Vector2i.DOWN]
			var d := active[cell+Vector2i.ONE]
			if maxf(maxf(a.y,b.y),maxf(c.y,d.y)) < .35: continue
			var p := (Vector2(cell)+Vector2.ONE*.5)*Geo.CELL
			var h := (b.x+c.x)*.5
			var yaw := posmod(hash(cell),4)*PI*.5
			var frame := Transform3D(Basis(Vector3.UP,yaw),Vector3(p.x,h,p.y))
			var heights := Color(a.x-h,b.x-h,c.x-h,d.x-h)
			var cover := Color(a.y,b.y,c.y,d.y)
			_set_patch(multimesh,count,frame,heights,cover)
			count += 1
			if nearest.length_squared() < NEAR_RADIUS*NEAR_RADIUS:
				_set_patch(_detail.multimesh,detail_count,frame,heights,cover)
				detail_count += 1
	multimesh.visible_instance_count = count
	_detail.multimesh.visible_instance_count = detail_count

func _set_patch(batch: MultiMesh, index: int, frame: Transform3D, heights: Color, cover: Color) -> void:
	batch.set_instance_transform(index,frame)
	batch.set_instance_custom_data(index,heights)
	batch.set_instance_color(index,cover)

static func atlas_open(p: Vector2, grass := false) -> bool:
	var parcel := (p-Geo.Harbor.town).abs()
	if parcel.x<96.0 and parcel.y<60.0: return false
	if p.distance_squared_to(Geo.Harbor.shore)<28.0*28.0: return false
	if Geo.Harbor.in_moon_windows(p): return false
	# District clearings reserve lines of sight for buildings and canopies.
	# Low flowers and grass may grow there, outside planted plots and paving.
	if grass: return not Country.cultivated(p)
	if p.distance_squared_to(Geo.Atlas.river_mill)<26.*26.: return false
	return not (Woodland.set_glade(p) or Country.tended(p) or Wetlands.tended(p) or Coast.tended(p)
		or Winter.tended(p) or Frontier.tended(p) or Geo.Atlas.ruin_tree_clearance(p))

func _open(world: Node, p: Vector2, height: float, atlas: float) -> bool:
	if height < Geo.LAKE_LEVEL+.38 or height > 222.0: return false
	if Geo.world_plan.occupied(p, 1.5): return false
	if atlas > .5:
		if Geo.Atlas.water_kind(p) != Geo.Atlas.WATER_NONE and height<Geo.Atlas.water_level(p)+.28: return false
		if Geo.Atlas.tidal_shelf_distance(p)<.83 or not atlas_open(p,true): return false
		for pad: Dictionary in Geo.Foundations.nearby(p):
			var delta := (p-Vector2(pad.center)).rotated(float(pad.yaw)).abs()-Vector2(pad.half)
			if maxf(delta.x,delta.y)<.38: return false
		return true
	if Geo.hunt_contains(p):
		return Geo.camp_at(p,26)<0 and not Geo.on_road(p,Geo.HUNT_ROAD,5.0) \
			and not Geo.on_road(p,Geo.FORD_ROAD,4.0) and not Geo.river_surface_contains(p,5.0)
	if Lake._castle_landmark(p) or Geo.on_road(p,Lake.OVERLOOK_PATH,3.0) or Geo.on_road(p,Lake.COVE_PATH,3.0):
		return false
	if Geo.GROUNDS.has_point(p) and world != null:
		return world._meadow_point_open(p,false)
	return true

func _patch(dense: bool) -> ArrayMesh:
	# Stamp the island's curved blades and seven-petalled flowers into a single
	# cell. UV2 carries each plant's local root, including the entire flower.
	var rng := RandomNumberGenerator.new()
	rng.seed = Geo.SEED ^ (81231 if dense else 291)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if dense:
		var base := _scatter(st,rng,Island._blades(rng),DENSE_ROWS,0)
		_scatter(st,rng,Island._daisy(),BLOOM_ROWS,base,4.0)
	else:
		_scatter(st,rng,_understory(rng),UNDERSTORY_ROWS,0)
	return st.commit()

func _scatter(st: SurfaceTool, rng: RandomNumberGenerator, plant: ArrayMesh, rows: int, base: int, kind := 0.) -> int:
	var arrays := plant.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	else:
		for j in points.size(): indices.append(j)
	for row in rows:
		for col in rows:
			var spot := Vector2(col+rng.randf(),row+rng.randf())/rows - Vector2.ONE*.5
			var root := spot*Geo.CELL
			var scale := rng.randf_range(.74,1.29)
			var axis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(1,scale,1))
			var foot := Vector3(root.x,0.,root.y)
			st.set_uv2(root)
			for j in points.size():
				st.set_uv(uv[j]+Vector2(kind,0))
				st.add_vertex(foot+axis*points[j])
			for j in indices: st.add_index(base+j)
			base += points.size()
	return base

func _understory(rng: RandomNumberGenerator) -> ArrayMesh:
	# The distant layer keeps broad silhouettes without the close-up bends.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var foot := out*rng.randf_range(.015,.16) - Vector3.UP*.026
		var edge := out.cross(Vector3.UP)*rng.randf_range(.024,.042)
		st.set_uv(Vector2(3,0))
		st.add_vertex(foot-edge)
		st.add_vertex(foot+edge)
		st.set_uv(Vector2(3,1))
		st.add_vertex(foot + out*rng.randf_range(.035,.13) + Vector3.UP*rng.randf_range(.18,.38))
	return st.commit()
