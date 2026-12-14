extends Node3D

const Survey := preload("res://games/princess/estate_survey.gd")
const Field := preload("res://games/princess/estate_field.gd")
const Meadow := preload("res://games/princess/estate_meadow.gd")
const Atlas := Survey.Atlas
const Woodland := preload("res://games/princess/estate_woodland.gd")
const TILE := 128
const STEPS := 32
const WATER_STEP := 8
const QUAY_WATER_STEP := 2
const RADIUS := 9
const FLOOR_RADIUS := 1
const LANDING_TILES := (2 * FLOOR_RADIUS + 1) * (2 * FLOOR_RADIUS + 1)
const DECOR_RADIUS := 6
const DETAIL_RADIUS := 2
const FULL_RADIUS := DETAIL_RADIUS+1
const SKYLINE := &"skyline_grid"
const SAMPLE_BUDGET_USEC := 4800
static var _quay_water_detail := Rect2(Survey.Harbor.moon_street+Vector2(-38,-25),Vector2(78,89))
static var _headwater_detail := Rect2(Survey.Harbor.moon_street+Vector2(75,8),Vector2(54,30))
signal terrain_ready(tile: MeshInstance3D, key: Vector2i)
var tiles := {}
var needs_floor := {}
var queue: Array[Vector2i] = []
var center := Vector2i(999,999)
var peers := {}
var _stream_frame := -1
var _sampling: HeightPatch
var ground_material := ShaderMaterial.new()
var atlas_water := ShaderMaterial.new()
var meadow: Meadow
var cover := Field.cover_paint()

func _exit_tree() -> void:
	Survey.clear_terrain_noise_cache()

func _init() -> void:
	ground_material.shader=preload("res://games/princess/assets/lakeside_ground.gdshader")
	ground_material.set_shader_parameter("grain",preload("res://games/cultivation/assets/meadow_turf.webp"))
	ground_material.set_shader_parameter("cliff_grain",preload("res://games/cultivation/assets/yunling_limestone.webp"))
	var uplands := Atlas.HIGHLAND_CLEARANCE
	ground_material.set_shader_parameter("highland_bounds",Vector4(uplands.position.x,uplands.position.y,uplands.end.x,uplands.end.y))
	atlas_water.shader = preload("res://games/princess/assets/estate_atlas_water.gdshader")
	Atlas.bind_water_field(atlas_water)
	var legacy := Atlas.ORIGINAL_WATER
	atlas_water.set_shader_parameter("legacy_water",Vector4(legacy.position.x,legacy.position.y,legacy.end.x,legacy.end.y))

static func key_for(p: Vector2) -> Vector2i:
	return Vector2i((p/TILE).floor())

func warm_landmarks(points: Array[Vector2]) -> void:
	for point in points:
		var key := key_for(point)
		if not tiles.has(key) or tiles[key].has_meta(SKYLINE):
			queue.erase(key)
			_load(key,true)

func remote_floors(points: Array) -> void:
	var next := {}
	for p: Vector3 in points:
		var key := key_for(Vector2(p.x,p.z))
		next[key] = true
	if next != peers:
		peers = next
		center = Vector2i(999,999)

func plan(p: Vector2) -> void:
	var at := key_for(p)
	if center != at:
		center = at
		_sampling = null
		var desired := {}
		needs_floor.clear()
		queue.clear()
		for x in range(-RADIUS,RADIUS+1):
			for z in range(-RADIUS,RADIUS+1):
				var k := at+Vector2i(x,z)
				desired[k] = true
				if maxi(absi(x),absi(z)) <= FLOOR_RADIUS: needs_floor[k] = true
		for remote: Vector2i in peers:
			for x in range(-FLOOR_RADIUS, FLOOR_RADIUS + 1):
				for z in range(-FLOOR_RADIUS, FLOOR_RADIUS + 1):
					var k := remote+Vector2i(x,z)
					desired[k] = true
					needs_floor[k] = true
		for k: Vector2i in tiles.keys():
			if not desired.has(k):
				tiles[k].queue_free()
				tiles.erase(k)
		var remote_centers: Array[Vector2i] = []
		var remote_neighbors: Array[Vector2i] = []
		var scenery: Array[Vector2i] = []
		for k: Vector2i in desired:
			var loaded: MeshInstance3D=tiles.get(k)
			var distance:=maxi(absi(k.x-center.x),absi(k.y-center.y))
			var pending := loaded==null or needs_floor.has(k) != loaded.has_node("Floor")
			if loaded!=null:
				var decoration:=loaded.get_node_or_null("Decoration")
				if _needs_decoration(decoration,distance) or (distance<=FULL_RADIUS and loaded.has_meta(SKYLINE)):
					pending = true
				elif distance>DECOR_RADIUS+1 and decoration!=null: decoration.queue_free()
			if not pending: continue
			if distance <= FLOOR_RADIUS: queue.append(k)
			elif peers.has(k): remote_centers.append(k)
			elif needs_floor.has(k): remote_neighbors.append(k)
			else: scenery.append(k)
		# A new visitor can be kilometres away. Load their current cell before
		# the surrounding ring or any of the host's distant scenery.
		var closer := func(a: Vector2i,b: Vector2i): return a.distance_squared_to(at)<b.distance_squared_to(at)
		queue.sort_custom(closer)
		queue.append_array(remote_centers)
		queue.append_array(remote_neighbors)
		scenery.sort_custom(closer)
		queue.append_array(scenery)

func reset_world() -> void:
	for tile: MeshInstance3D in tiles.values():
		remove_child(tile)
		tile.queue_free()
	tiles.clear()
	queue.clear()
	needs_floor.clear()
	peers.clear()
	_stream_frame = -1
	_sampling = null
	center = Vector2i.MAX
	if meadow: meadow.reset_world()


func _ensure_meadow() -> void:
	if meadow == null:
		meadow = Meadow.new()
		add_child(meadow)

func set_roads(segments: Array) -> void:
	_ensure_meadow()
	meadow.set_roads(segments)

func follow_player(p: Vector2) -> void:
	# Several physics ticks and a presence update can share one drawn frame.
	# Don't pay for another scenery batch on each catch-up tick.
	_advance(p,false,Engine.get_process_frames())

func follow(p: Vector2, immediate := false, warm := false) -> void:
	# Landing, preloading and capture tools can advance explicitly between frames.
	_advance(p,immediate or warm,-1)

func _advance(p: Vector2, landing: bool, frame: int) -> void:
	plan(p)
	var floors_only := frame >= 0 and frame == _stream_frame
	var until := Time.get_ticks_usec()+(SAMPLE_BUDGET_USEC if frame >= 0 else 2400)
	while not queue.is_empty():
		var k := queue.front() as Vector2i
		if floors_only and not needs_floor.has(k): break
		if Time.get_ticks_usec()>until:
			if not landing or maxi(absi(k.x-center.x),absi(k.y-center.y))>FLOOR_RADIUS: break
		if frame >= 0:
			_stream_frame = frame
			if not needs_floor.has(k) and not _prepare_heights(k,until): break
		queue.pop_front()
		_load(k)
	_ensure_meadow()
	meadow.follow(p,tiles,TILE,STEPS)
	cover.set_shader_parameter("footsteps",Vector3(p.x,0,p.y))

func prepare_landing(point: Vector2, progress: Callable) -> bool:
	plan(point)
	var remaining := landing_chunks_pending()
	while remaining > 0:
		if not load_landing_chunk():
			return false
		remaining = landing_chunks_pending()
		await progress.call(LANDING_TILES - remaining, LANDING_TILES)
	return center == key_for(point) and landing_chunks_pending() == 0


func landing_chunks_pending() -> int:
	var remaining := 0
	for x in range(-FLOOR_RADIUS, FLOOR_RADIUS + 1):
		for z in range(-FLOOR_RADIUS, FLOOR_RADIUS + 1):
			var tile: MeshInstance3D = tiles.get(center+Vector2i(x,z))
			if not is_instance_valid(tile) or not tile.has_node("Floor"):
				remaining += 1
	return remaining

func load_landing_chunk() -> bool:
	# Load the nearest missing collision tile only. The rest of the view is
	# streamed normally after the player arrives.
	for key: Vector2i in queue:
		if maxi(absi(key.x-center.x),absi(key.y-center.y)) > FLOOR_RADIUS: continue
		var tile: MeshInstance3D = tiles.get(key)
		if is_instance_valid(tile) and tile.has_node("Floor"): continue
		queue.erase(key)
		_load(key)
		return true
	return false

func _load(key: Vector2i, landmark := false) -> void:
	var distance := maxi(absi(key.x-center.x),absi(key.y-center.y))
	var distant := distance>FULL_RADIUS and not needs_floor.has(key) and not landmark
	var tile: MeshInstance3D = tiles.get(key)
	if tile == null:
		tile = MeshInstance3D.new()
		if distant: tile.set_meta(SKYLINE,true)
		else: tile.mesh = _mesh(key)
		tile.material_override = ground_material
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.position = Vector3(key.x*TILE,0,key.y*TILE)
		add_child(tile)
		tiles[key] = tile
		_add_water(tile,key)
	elif not distant and tile.has_meta(SKYLINE):
		# Promote before collision or vegetation can read it. Keep full detail
		# until eviction to avoid rebuilding around a streaming boundary.
		tile.mesh = _mesh(key)
		tile.remove_meta(SKYLINE)
	var roots := PackedVector3Array()
	_sync_decoration(tile,key,roots)
	if tile.mesh == null:
		tile.mesh = _mesh(key,true,roots)
	elif not roots.is_empty() and tile.has_meta(SKYLINE) and tile.mesh.surface_get_array_len(0)==_skyline.coords.size():
		# A bare skyline tile may reach the planting radius several frames
		# later. Retain its samples and only split faces that need support.
		var arrays := tile.mesh.surface_get_arrays(0)
		if _fit_roots(arrays,roots): tile.mesh = _surface(arrays)
	if not tile.has_meta(SKYLINE):
		terrain_ready.emit(tile,key)
	var old := tile.get_node_or_null("Floor")
	if needs_floor.has(key) and old == null:
		var floor_body := StaticBody3D.new()
		floor_body.name = "Floor"
		var col := CollisionShape3D.new()
		col.shape = tile.mesh.create_trimesh_shape()
		floor_body.add_child(col)
		tile.add_child(floor_body)
	elif old != null and not needs_floor.has(key):
		tile.remove_child(old)
		old.queue_free()

# On approach, replace a skyline-only forest before it can be seen up
# close. A one-tile buffer prevents replanting when crossing back and forth.
static func _needs_decoration(decoration: Node, distance: int) -> bool:
	if distance > DECOR_RADIUS: return false
	if decoration == null or decoration.is_queued_for_deletion(): return true
	if decoration.has_meta(Field.DISTANT): return distance <= DETAIL_RADIUS
	return distance > DETAIL_RADIUS+1

func _sync_decoration(tile: MeshInstance3D,key: Vector2i,roots: PackedVector3Array) -> void:
	var distance := maxi(absi(key.x-center.x),absi(key.y-center.y))
	var decoration := tile.get_node_or_null("Decoration")
	if _needs_decoration(decoration,distance):
		if decoration != null:
			tile.remove_child(decoration)
			decoration.queue_free()
		_decorate(tile,key,distance>DETAIL_RADIUS,roots)
	elif distance>DECOR_RADIUS+1 and decoration!=null:
		decoration.queue_free()

# A distant tile uses 16 m cells inside, but keeps the exact 4 m rim and
# central differences of a walking tile. Indices and sample addresses are
# shared by all chunks. Near vertices retain row order for the grass sampler.
class GridLayout:
	const STRIDE := STEPS+3
	var coords: Array[Vector2i] = []
	var taps: Array[Vector2i] = []
	var radius := PackedInt32Array()
	var triangles := PackedInt32Array()
	var faces: Dictionary[Vector2i,PackedInt32Array] = {}

	static func address(p: Vector2i) -> int:
		return (p.y+1)*STRIDE+p.x+1

	func _init(step: int) -> void:
		var ids := {}
		for z in range(0,STEPS+1,step):
			for x in range(0,STEPS+1,step):
				_vertex(ids,Vector2i(x,z),step)
		for z in range(0,STEPS,step):
			for x in range(0,STEPS,step):
				var first := triangles.size()
				var a := Vector2i(x,z)
				var b := a+Vector2i.RIGHT*step
				var c := a+Vector2i.DOWN*step
				var d := a+Vector2i.ONE*step
				if step == 1 or (x>0 and z>0 and d.x<STEPS and d.y<STEPS):
					triangles.append_array(PackedInt32Array([ids[a],ids[b],ids[c],ids[b],ids[d],ids[c]]))
					if step>1: faces[a/step] = PackedInt32Array([first,first+3])
					continue
				# Cut only the outer edge of a transition cell into four pieces.
				var mid := _vertex(ids,a+Vector2i.ONE*(step>>1),step>>1)
				var corners := [a,b,d,c,a]
				var intervals := [1 if z==0 else step,1 if d.x==STEPS else step,
					1 if d.y==STEPS else step,1 if x==0 else step]
				for side in 4:
					var stride: int = intervals[side]
					var direction: Vector2i = (corners[side+1]-corners[side]).sign()
					for offset in range(0,step,stride):
						var p: Vector2i = corners[side]+direction*offset
						triangles.append(mid)
						triangles.append(_vertex(ids,p,1))
						triangles.append(_vertex(ids,p+direction*stride,1))
				faces[a/step] = PackedInt32Array(range(first,triangles.size(),3))
		var unique := {}
		for i in coords.size():
			var p := coords[i]
			unique[p] = true
			for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				unique[p+dir*radius[i]] = true
		taps.assign(unique.keys())

	func _vertex(ids: Dictionary,p: Vector2i,step: int) -> int:
		if ids.has(p): return ids[p]
		var index := coords.size()
		ids[p] = index
		coords.append(p)
		radius.append(1 if p.x==0 or p.y==0 or p.x==STEPS or p.y==STEPS else step)
		return index

static var _walking := GridLayout.new(1)
const SKYLINE_STEP := 4
static var _skyline := GridLayout.new(SKYLINE_STEP)

# One pending surface at a time. Never publish a partial mesh or defer a floor.
class HeightPatch:
	var layout: GridLayout
	var origin: Vector2
	var heights := PackedFloat32Array()
	var cursor := 0

	func _init(grid: GridLayout, base: Vector2) -> void:
		layout = grid
		origin = base
		heights.resize(GridLayout.STRIDE*GridLayout.STRIDE)

	func advance(until := 0) -> bool:
		while cursor < layout.taps.size():
			var stop := mini(cursor+32,layout.taps.size())
			for i in range(cursor,stop):
				var coord := layout.taps[i]
				heights[GridLayout.address(coord)] = Survey.grid_height(origin+Vector2(coord)*Survey.CELL)
			cursor = stop
			if until and Time.get_ticks_usec() >= until: return false
		return true

func _prepare_heights(key: Vector2i, until: int) -> bool:
	var far := maxi(absi(key.x-center.x),absi(key.y-center.y)) > FULL_RADIUS
	var tile: MeshInstance3D = tiles.get(key)
	if tile and (far or not tile.has_meta(SKYLINE)): return true
	var layout := _skyline if far else _walking
	var origin := Vector2(key*TILE)
	if not _sampling or _sampling.origin != origin or _sampling.layout != layout:
		_sampling = HeightPatch.new(layout,origin)
	return _sampling.advance(until)

# Full tiles, coarse rims, physics and the local map share these samples.
func _height_patch(layout: GridLayout, origin: Vector2) -> PackedFloat32Array:
	var patch := _sampling
	if patch and patch.origin == origin and patch.layout == layout:
		_sampling = null
	else:
		patch = HeightPatch.new(layout,origin)
	patch.advance()
	return patch.heights


func _mesh(key: Vector2i, distant := false, roots := PackedVector3Array()) -> ArrayMesh:
	var layout := _skyline if distant else _walking
	var origin := Vector2(key*TILE)
	var heights := _height_patch(layout, origin)
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var roads := PackedVector2Array()
	var normals := PackedVector3Array()
	for i in layout.coords.size():
		var coord := layout.coords[i]
		var local := Vector2(coord)*Survey.CELL
		var p := origin+local
		var idx := GridLayout.address(coord)
		var h := heights[idx]
		var dx := layout.radius[i]
		var dz := dx*GridLayout.STRIDE
		vertices.append(Vector3(local.x,h,local.y))
		var tint := Survey.plant_tint(p,h)
		colors.append(tint)
		var road := Atlas.road_at(p)*tint.a if tint.a>.001 else 0.0
		roads.append(Vector2(maxf(road, Survey.world_plan.road_at(p)), Survey.Harbor.paving_at(p)))
		normals.append(Vector3(heights[idx-dx]-heights[idx+dx],Survey.CELL*2.0*dx,
			heights[idx-dz]-heights[idx+dz]).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV2]=roads
	arrays[Mesh.ARRAY_INDEX]=layout.triangles
	if distant and not roots.is_empty(): _fit_roots(arrays,roots)
	return _surface(arrays)

static func _surface(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# Tree placements are fixed across all LODs. A 16 m triangle can miss the
# surveyed ground at a trunk by metres. Pin its interior to the planted root
# instead of moving the tree, resampling the tile, or changing the shared rim.
static func _fit_roots(arrays: Array, roots: PackedVector3Array) -> bool:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var roads: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX].duplicate()
	arrays[Mesh.ARRAY_INDEX] = indices
	# ArrayMesh may have generated tangent data when this tile first entered
	# view. Rebuild that derived channel with the updated vertex count.
	arrays[Mesh.ARRAY_TANGENT] = null
	var cuts: Dictionary[Vector2i,PackedInt32Array] = {}
	for root in roots:
		var point := Vector2(root.x,root.z)
		var cell := Vector2i(point/(SKYLINE_STEP*Survey.CELL))
		if not _skyline.faces.has(cell): continue
		var faces: PackedInt32Array = cuts.get(cell,_skyline.faces[cell])
		for j in faces:
			var a := indices[j]
			var b := indices[j+1]
			var c := indices[j+2]
			var va := vertices[a]
			var vb := vertices[b]
			var vc := vertices[c]
			var ab := Vector2(vb.x-va.x,vb.z-va.z)
			var ac := Vector2(vc.x-va.x,vc.z-va.z)
			var offset := point-Vector2(va.x,va.z)
			var area := ab.cross(ac)
			if area<=0.00001: continue
			var v := offset.cross(ac)/area
			var w := ab.cross(offset)/area
			var u := 1.0-v-w
			if minf(u,minf(v,w))<0.: continue
			if absf(va.y*u+vb.y*v+vc.y*w-root.y)<.04: break
			# Keep all three new faces wound even on an exact diagonal.
			if minf(u,minf(v,w))<.001:
				var inset := (va+vb+vc)/3.
				root.x = lerpf(root.x,inset.x,.003)
				root.z = lerpf(root.z,inset.z,.003)
			var id := vertices.size()
			vertices.append(root)
			normals.append((normals[a]*u+normals[b]*v+normals[c]*w).normalized())
			colors.append(colors[a]*u+colors[b]*v+colors[c]*w)
			roads.append(roads[a]*u+roads[b]*v+roads[c]*w)
			indices[j+2] = id
			if not cuts.has(cell): faces = faces.duplicate()
			faces.append(indices.size())
			faces.append(indices.size()+3)
			indices.append_array(PackedInt32Array([b,c,id,c,a,id]))
			cuts[cell] = faces
			break
	return vertices.size()>_skyline.coords.size()

func _add_water(tile: MeshInstance3D,key: Vector2i) -> void:
	var base := Vector2(key*TILE)
	var site := Rect2(base,Vector2.ONE*TILE)
	if not Atlas.BOUNDS.intersects(site): return
	if not Atlas.supports_atlas_water(site): return
	var step := QUAY_WATER_STEP if _detail_water(site) else WATER_STEP
	var grid := ceili(float(TILE)/step)+1
	var edge_neighbors := [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]
	var coarse_edges: Array[bool] = []
	for direction: Vector2 in edge_neighbors:
		var adjacent := Rect2(base+direction*TILE,site.size)
		coarse_edges.append(step<WATER_STEP and not _detail_water(adjacent))
	var samples := PackedVector3Array()
	samples.resize(grid*grid)
	var wet := false
	for row in grid:
		for col in grid:
			var point := base+Vector2(col,row)*step
			var sample := _water_sample(point)
			# Match the neighbouring eight-metre mesh along the outer seam.
			if (col==0 and coarse_edges[0]) or (col==grid-1 and coarse_edges[1]):
				sample = _water_edge_sample(point,Vector2.DOWN,sample)
			if (row==0 and coarse_edges[2]) or (row==grid-1 and coarse_edges[3]):
				sample = _water_edge_sample(point,Vector2.RIGHT,sample)
			if sample.y<=0.0: continue
			samples[row*grid+col] = sample
			wet = true
	if not wet: return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in grid-1:
		for col in grid-1:
			var first := row*grid+col
			var quad := [samples[first],samples[first+1],samples[first+grid],samples[first+grid+1]]
			var surface_sample := Vector3.ZERO
			for sample: Vector3 in quad:
				if sample.y > 0.0:
					surface_sample = sample
					break
			if surface_sample.y == 0.0: continue
			var separated := false
			for sample: Vector3 in quad:
				if sample.y>0.0 and sample.y!=surface_sample.y and absf(sample.x-surface_sample.x)>6.0:
					separated = true
					break
			if not separated:
				_water_quad(surface,quad,surface_sample,Vector2(col,row)*step,step,false)
			else:
				var kinds := {}
				for sample: Vector3 in quad:
					if sample.y>0.0 and not kinds.has(sample.y): kinds[sample.y] = sample
				for sample: Vector3 in kinds.values():
					_water_quad(surface,quad,sample,Vector2(col,row)*step,step,true)
	var water := MeshInstance3D.new()
	water.name = "AtlasWater"
	water.mesh = surface.commit()
	water.material_override = atlas_water
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(water)

func _detail_water(site: Rect2) -> bool:
	return site.intersects(_quay_water_detail) or site.intersects(_headwater_detail) or site.intersects(Atlas.canal_bounds)

func _water_sample(point: Vector2) -> Vector3:
	var kind := Atlas.water_kind(point)
	return Vector3(Atlas.water_level(point),kind,0.0) if kind!=Atlas.WATER_NONE else Vector3.ZERO

func _water_edge_sample(point: Vector2,axis: Vector2,current: Vector3) -> Vector3:
	var offset := fposmod(point.dot(axis),float(WATER_STEP))
	if offset<.001: return current
	var ends := point-axis*offset
	var left := _water_sample(ends)
	var right := _water_sample(ends+axis*WATER_STEP)
	if left.y<=0.0: return right
	if right.y<=0.0: return left
	if left.y!=right.y and absf(left.x-right.x)>6.0: return current
	var t := offset/float(WATER_STEP)
	return Vector3(lerpf(left.x,right.x,t),left.y if t<.5 else right.y,0.0)

func _water_quad(surface: SurfaceTool,quad: Array,anchor: Vector3,offset: Vector2,step: int,separated: bool) -> void:
	for corner: int in [0,1,2,1,3,2]:
		var sample: Vector3 = quad[corner]
		if sample.y==0.0 or (separated and sample.y!=anchor.y): sample = Vector3(anchor.x,anchor.y,0.0)
		surface.set_uv(Vector2(sample.y,1.0 if separated else .0))
		surface.add_vertex(Vector3(offset.x+float(corner%2)*step,sample.x,offset.y+float(corner>>1)*step))

func _decorate(tile: MeshInstance3D,key: Vector2i,distant_tile: bool,roots: PackedVector3Array) -> void:
	var rng := RandomNumberGenerator.new()
	var seed_value := Survey.world_plan.world_seed if Survey.world_plan.world_seed else Survey.SEED
	rng.seed = int(hash(Vector3i(key.x,key.y,seed_value)))
	var trees: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	var willows: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var decoration:=Node3D.new()
	decoration.name="Decoration"
	if distant_tile: decoration.set_meta(Field.DISTANT,true)
	tile.add_child(decoration)
	var midpoint := Vector2(key*TILE)+Vector2.ONE*TILE*.5
	if Atlas.terrain_weight(midpoint)>.65:
		_decorate_atlas(decoration,key,rng,roots)
		return
	var region := Survey.biome(midpoint)
	if region<0: return
	# Hash tile coordinates instead of laying variations in repeated diagonal bands.
	var tile_variant := posmod(hash(Vector3i(key.x,key.y,region+seed_value)),Field.VARIANTS)
	# The distant sample is a strict prefix of the detailed sample. Keep
	# consuming random draws for skipped stones and flowers in the same order.
	var sample_count := (52 if region==1 else 24) if distant_tile else (144 if region==1 else (68 if region==2 else (50 if region==3 else 64)))
	for i in sample_count:
		var offset := Vector2(rng.randf(),rng.randf())*TILE
		var p := Vector2(key*TILE)+offset
		if Survey.world_plan.occupied(p, 3.6): continue
		if not Survey.hunt_contains(p) or Survey.camp_at(p,27)>=0 or p.distance_to(Survey.DRINK)<14 or Survey.on_road(p,Survey.HUNT_ROAD,6.5) or Survey.on_road(p,Survey.FORD_ROAD,5.0): continue
		if Survey.river_surface_contains(p,5.0): continue
		var normal:=Survey.floor_normal(p)
		if i%5==1:
			var size:=rng.randf_range(.85,2.0)
			var yaw := rng.randf_range(0.0,TAU)
			# These clusters are decorative only. Keep the launch clearing
			# readable without changing the random sequence for actual trees.
			if distant_tile or p.distance_squared_to(Survey.WHITE_CRAG)<16.*16.: continue
			stones.append(Field.stone_placement(offset,Survey.floor_at(p),normal,yaw,size))
		elif i%3==0:
			var flower_size:=rng.randf_range(.82,1.2)
			var flower_basis:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf_range(0.0,TAU))
			if distant_tile: continue
			flowers.append(Transform3D(flower_basis.scaled(Vector3.ONE*flower_size),Vector3(offset.x,Survey.floor_at(p)-.035,offset.y)))
		else:
			if normal.y<.74: continue
			var canopy_noise:=Survey._terrain_noise(p,.0032)*.68+Survey._terrain_noise(p,.012)*.32
			var canopy_patch:=smoothstep(.31,.72,canopy_noise)
			var sparse_cover:=.20 if region==0 else (.46 if region==1 else (.25 if region==2 else .12))
			if rng.randf()>lerpf(sparse_cover,1.0,canopy_patch): continue
			var tree_size:=rng.randf_range(.92,2.15)
			var base := Vector3(offset.x,Survey.floor_at(p),offset.y)
			if distant_tile: roots.append(base)
			var tree:=Transform3D(Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*tree_size),base-Vector3.UP*.06)
			var roll:=rng.randf()
			var near_river:=Survey.river_weight(p.y)>.08 and absf(p.x-Survey.river_x(p.y))<92.0
			var model:=Field.Model.BROADLEAF
			if region==1:
				model=Field.Model.WILLOW if near_river and roll<.54 else (Field.Model.PINE if roll>.88 else Field.Model.BROADLEAF)
			elif region==2:
				model=Field.Model.PINE if roll<.76 else Field.Model.BROADLEAF
			elif region==3:
				model=Field.Model.PINE
			elif near_river:
				model=Field.Model.WILLOW if roll<.58 else Field.Model.BROADLEAF
			# Small copses on sheltered slopes, spaced clear of thresholds
			# and the hunting trail. Use a separate sequence for stable LODs.
			if region == 0 and Survey.world_plan.world_seed and canopy_patch > .38:
				var copse := RandomNumberGenerator.new()
				copse.seed = hash(Vector3i(roundi(p.x),roundi(p.y),seed_value))
				for j in copse.randi_range(2,5):
					var delta := Vector2.from_angle(copse.randf()*TAU) * copse.randf_range(3.,8.)
					if not Rect2(Vector2.ZERO, Vector2.ONE*TILE).has_point(offset+delta): continue
					var pos := p+delta
					if not _open_hunt(pos) or Survey.floor_normal(pos).y < .81: continue
					var at := Vector3(offset.x+delta.x,Survey.floor_at(pos),offset.y+delta.y)
					if distant_tile: roots.append(at)
					var canopy := Basis(Vector3.UP,copse.randf()*TAU).scaled(Vector3.ONE*copse.randf_range(.79,1.65))
					trees.append(Transform3D(canopy,at-Vector3.UP*.06))
			if model==Field.Model.PINE: pines.append(tree)
			elif model==Field.Model.WILLOW: willows.append(tree)
			else: trees.append(tree)
	if not distant_tile and region!=3:
		Field.understory(decoration,trees+willows+pines,Vector2(key*TILE),_open_hunt)
	if not trees.is_empty(): Field.batch(decoration,Field.Model.BROADLEAF,trees,tile_variant,790.0)
	if not pines.is_empty(): Field.batch(decoration,Field.Model.PINE,pines,posmod(tile_variant+1,Field.VARIANTS),790.0)
	if not willows.is_empty(): Field.batch(decoration,Field.Model.WILLOW,willows,posmod(tile_variant+2,Field.VARIANTS),790.0)
	var stone_variant:=0 if region==0 else (2 if region==1 else 1)
	if not stones.is_empty(): Field.batch(decoration,Field.Model.STONES,stones,stone_variant,200.0)
	if not flowers.is_empty(): Field.batch(decoration,Field.Model.FLOWERS,flowers,posmod(tile_variant+1,Field.VARIANTS),120.0)
	var grasses: Array[Transform3D]=[]
	var grass_count:=0 if distant_tile else 400
	for i in grass_count:
		var offset:=Vector2(rng.randf(),rng.randf())*TILE
		var p:=Vector2(key*TILE)+offset
		if Survey.world_plan.occupied(p, 3.6): continue
		if not Survey.hunt_contains(p) or Survey.camp_at(p,25)>=0 or Survey.on_road(p,Survey.HUNT_ROAD,3.35) or Survey.on_road(p,Survey.FORD_ROAD,2.45): continue
		if Survey.river_surface_contains(p,7.0): continue
		var size:=rng.randf_range(.72,1.28)
		var normal:=Survey.floor_normal(p)
		var frame:=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf_range(0.0,TAU))
		grasses.append(Transform3D(frame.scaled(Vector3(size,size*rng.randf_range(.82,1.18),size)),
			Vector3(offset.x,Survey.floor_at(p)-.04,offset.y)))
	if not grasses.is_empty(): Field.batch(decoration,Field.Model.GRASS,grasses,tile_variant,170.0)

static func _open_hunt(p: Vector2) -> bool:
	return not Survey.world_plan.occupied(p, 2.) and Survey.hunt_contains(p) and Survey.camp_at(p,28)<0 and p.distance_to(Survey.DRINK)>13 \
		and not Survey.on_road(p,Survey.HUNT_ROAD,6.0) and not Survey.on_road(p,Survey.FORD_ROAD,5.0) \
		and not Survey.river_surface_contains(p,5.0)

static func _open_atlas(p: Vector2) -> bool:
	return Atlas.water_kind(p)==Atlas.WATER_NONE and Atlas.road_at(p)<.08 and Meadow.atlas_open(p) and not Survey.world_plan.occupied(p, 2.)

func _decorate_atlas(parent: Node3D,key: Vector2i,rng: RandomNumberGenerator,roots: PackedVector3Array) -> void:
	var base := Vector2(key*TILE)
	var distant := parent.has_meta(Field.DISTANT)
	var cedars: Array[Transform3D] = []
	var sets: Dictionary[int,Array] = {}
	var variant := posmod(hash(key),Field.VARIANTS)
	for i in (37 if distant else 148):
		var offset := Vector2(rng.randf(),rng.randf())*TILE
		var p := base+offset
		if Atlas.terrain_weight(p)<.62 or Atlas.water_kind(p)!=Atlas.WATER_NONE: continue
		if Atlas.road_at(p)>.11 or Survey.world_plan.occupied(p, 3.6): continue
		if not Meadow.atlas_open(p) or Atlas.tidal_shelf_distance(p)<1.10: continue
		if p.distance_squared_to(Atlas.position_of(1)) < 39.*39.: continue
		var region := Atlas.region_at(p)
		var woodland := Woodland.spring_canopy(p)
		var h := Survey.floor_at(p)
		var normal := Survey.floor_normal(p)
		if h<.75 or normal.y<.67: continue
		var roll := rng.randf()
		var climate := .5+.24*sin(p.x*.015+p.y*.011)+.25*cos(p.x*.008-p.y*.017)
		var model := Field.Model.GRASS
		var scale := rng.randf_range(.8,1.26)
		if normal.y<.82 or (h>230.0 and region==8):
			if roll>.18: continue
			model = Field.Model.STONES
			scale *= 1.4
		elif region in [0,1,2,3,5,7,8] and roll<climate * (.54 if region==0 else .27)+woodland*.30:
			model = Field.Model.PINE if region in [2,5,8] else Field.Model.BROADLEAF
			if region in [1,7] and i%3!=0: model = Field.Model.WILLOW
			scale *= rng.randf_range(1.12,2.45)
		elif roll>0.93:
			model = Field.Model.FLOWERS
		var frame := Basis(Vector3.UP,rng.randf_range(0,TAU))
		if distant and model in [Field.Model.BROADLEAF,Field.Model.PINE,Field.Model.WILLOW]:
			roots.append(Vector3(offset.x,h,offset.y))
		if model == Field.Model.PINE and region==8 and Atlas.upland_meadow(p)<.5:
			cedars.append(Transform3D(frame.scaled(Vector3.ONE*scale),Vector3(offset.x,h-.055,offset.y)))
			continue
		if distant and model==Field.Model.STONES: continue
		if model == Field.Model.GRASS or model == Field.Model.FLOWERS:
			if distant or region==8: continue
			frame = Basis(Quaternion(Vector3.UP,normal))*frame
		var placement := Transform3D(frame.scaled(Vector3.ONE*scale),Vector3(offset.x,h-.055,offset.y))
		if not sets.has(model): sets[model] = []
		sets[model].append(placement)
	Field.forest(parent,"MountainPine","cedar",cedars,820.0)
	for model: int in sets:
		var views: Array[Transform3D] = []
		views.assign(sets[model])
		var reach := 820.0 if model in [Field.Model.BROADLEAF,Field.Model.PINE,Field.Model.WILLOW] else 175.0
		Field.batch(parent,model,views,variant,reach)
		if not distant and model in [Field.Model.BROADLEAF,Field.Model.WILLOW,Field.Model.PINE]:
			Field.understory(parent,views,base,_open_atlas)
