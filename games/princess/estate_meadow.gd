extends MultiMeshInstance3D
## One movable batch of close grass. Each instance covers exactly one pair of
## triangles in the existing terrain. Heights and clearances persist across steps.

const Geo := preload("res://games/princess/estate_survey.gd")
const Lake := preload("res://games/princess/estate_lakefront.gd")
const Woodland := preload("res://games/princess/estate_woodland.gd")
const Country := preload("res://games/princess/estate_country.gd")
const Wetlands := preload("res://games/princess/estate_wetlands.gd")
const Coast := preload("res://games/princess/estate_coast.gd")
const Winter := preload("res://games/princess/estate_winter.gd")
const Frontier := preload("res://games/princess/estate_frontier.gd")
const RADIUS := 7
const SIDE := RADIUS * 2 + 1
const TUFT_ROWS := 11

var _center := Vector2i.MAX
var _corners: Dictionary[Vector2i,Vector2] = {}
var _samples: Dictionary[Vector2i,Array] = {}

func _init() -> void:
	name = "MeadowBlades"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 3.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/princess/assets/meadow_blades.gdshader")
	paint.set_shader_parameter("cell_width",Geo.CELL)
	material_override = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _blades()
	multimesh.instance_count = SIDE * SIDE
	multimesh.visible_instance_count = 0

func follow(point: Vector2, tiles: Dictionary, tile_width: int, steps: int) -> void:
	var at := Vector2i((point/Geo.CELL).floor())
	if _center == at: return
	var start := at - Vector2i.ONE * RADIUS
	var last := start + Vector2i.ONE * SIDE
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
			if tile == null:
				multimesh.visible_instance_count = 0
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
			var cover := smoothstep(.01,.09,tint.g-maxf(tint.r,tint.b)) * smoothstep(.78,.94,normal.y)
			if cover > 0.0 and (maxf(roads.x,roads.y) > .08 or not _open(world,p,height,tint.a)):
				cover = 0.0
			active[corner] = Vector2(height,cover)
	_corners = active
	_center = at
	var count := 0
	for z in range(start.y,last.y):
		for x in range(start.x,last.x):
			var cell := Vector2i(x,z)
			var a := active[cell]
			var b := active[cell+Vector2i.RIGHT]
			var c := active[cell+Vector2i.DOWN]
			var d := active[cell+Vector2i.ONE]
			if maxf(maxf(a.y,b.y),maxf(c.y,d.y)) < .35: continue
			var p := (Vector2(cell)+Vector2.ONE*.5)*Geo.CELL
			var h := (b.x+c.x)*.5
			var yaw := posmod(hash(cell),4)*PI*.5
			multimesh.set_instance_transform(count,Transform3D(Basis(Vector3.UP,yaw),Vector3(p.x,h,p.y)))
			multimesh.set_instance_custom_data(count,Color(a.x-h,b.x-h,c.x-h,d.x-h))
			multimesh.set_instance_color(count,Color(a.y,b.y,c.y,d.y))
			count += 1
	multimesh.visible_instance_count = count

static func atlas_open(p: Vector2) -> bool:
	var parcel := (p-Geo.Harbor.town).abs()
	if parcel.x<96.0 and parcel.y<60.0: return false
	if p.distance_squared_to(Geo.Harbor.shore)<28.0*28.0: return false
	if Geo.Harbor.in_moon_windows(p): return false
	return not (Woodland.set_glade(p) or Country.tended(p) or Wetlands.tended(p) or Coast.tended(p)
		or Winter.tended(p) or Frontier.tended(p) or Geo.Atlas.ruin_tree_clearance(p))

func _open(world: Node, p: Vector2, height: float, atlas: float) -> bool:
	if height < Geo.LAKE_LEVEL+.7 or height > 190.0: return false
	if atlas > .5:
		if Geo.Atlas.water_kind(p) != Geo.Atlas.WATER_NONE or not atlas_open(p): return false
		for pad: Dictionary in Geo.Foundations.nearby(p):
			var delta := (p-Vector2(pad.center)).rotated(float(pad.yaw)).abs()-Vector2(pad.half)
			if maxf(delta.x,delta.y)<2.0: return false
		return true
	if Geo.hunt_contains(p):
		return Geo.camp_at(p,26)<0 and not Geo.on_road(p,Geo.HUNT_ROAD,5.0) \
			and not Geo.on_road(p,Geo.FORD_ROAD,4.0) and not Geo.river_surface_contains(p,5.0)
	if Lake._castle_landmark(p) or Geo.on_road(p,Lake.OVERLOOK_PATH,3.0) or Geo.on_road(p,Lake.COVE_PATH,3.0):
		return false
	if Geo.GROUNDS.has_point(p) and world != null:
		return world._meadow_point_open(p)
	return true

func _blades() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = Geo.SEED + 291
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in TUFT_ROWS * TUFT_ROWS:
		var cell := Vector2(i%TUFT_ROWS,floori(float(i)/TUFT_ROWS))
		var tuft := (cell+Vector2(rng.randf(),rng.randf()))/TUFT_ROWS
		var size := rng.randf_range(.17,.36)
		for j in 7:
			var angle := rng.randf_range(0.0,TAU)
			var outward := Vector2.from_angle(angle)
			var root := (tuft-Vector2.ONE*.5)*Geo.CELL + outward*rng.randf_range(.015,.18)
			root = root.clamp(Vector2.ONE*(-Geo.CELL*.5+.01),Vector2.ONE*(Geo.CELL*.5-.01))
			var half_width := rng.randf_range(.024,.046)
			var reach := size*(1.34 if j == 0 else rng.randf_range(.65,1.25))
			var lean := rng.randf_range(.09,.61)
			var origin := Vector3(root.x,0,root.y)
			var edge := Vector3(-outward.y,0,outward.x)*half_width
			var bend := Vector3(outward.x,0,outward.y)*lean*reach
			mesh.set_uv2(root)
			mesh.set_uv(Vector2(0,0))
			mesh.add_vertex(origin-edge)
			mesh.set_uv(Vector2(1,0))
			mesh.add_vertex(origin+edge)
			# Let the taller shoots curve above the shorter blades in each clump.
			if j == 0:
				var center := origin + Vector3.UP*reach*.67 + bend*.32
				var left := center-edge*.64
				var right := center+edge*.64
				mesh.set_uv(Vector2(.05,.67))
				mesh.add_vertex(left)
				mesh.add_vertex(left)
				mesh.set_uv(Vector2(1,0))
				mesh.add_vertex(origin+edge)
				mesh.set_uv(Vector2(.95,.67))
				mesh.add_vertex(right)
				mesh.set_uv(Vector2(.05,.67))
				mesh.add_vertex(left)
				mesh.set_uv(Vector2(.95,.67))
				mesh.add_vertex(right)
			mesh.set_uv(Vector2(.5,1))
			mesh.add_vertex(origin+Vector3.UP*reach+bend)
	mesh.index()
	return mesh.commit()
