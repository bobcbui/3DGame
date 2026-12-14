extends RefCounted
## Harvestable stands share their original MultiMeshes. The save stores only
## missing roots and player plantings, never chunk names or GPU instance slots.

const Field := preload("res://games/princess/estate_field.gd")
const Meadow := preload("res://games/princess/estate_meadow.gd")
const Geo := Field.Geo
const GROW_SECONDS := 180.0
const SPACING := 3.2
const CELL := 16.0

class Stand:
	var layers: Array[MultiMeshInstance3D] = []
	var frames: Array
	var keys := PackedStringArray()

class Stem:
	var id: String
	var base: Vector3
	var frame: Transform3D
	var stand: Stand
	var sapling: MeshInstance3D

	func radius() -> float:
		return clampf(frame.basis.x.length()*.32,.32,1.1)

var _estate
var _construction
var _cells: Dictionary[Vector2i, Array] = {}
var _trees: Dictionary[String, Stem] = {}
var _removed := {}
var _planted := {}
var _now := 0.0
var _growth_left := 0.0


func setup(game, save: Dictionary) -> void:
	_estate = game.estate
	_construction = game.get("construction")
	_estate.outside.set_meta(Field.TIMBER,self)
	_now = Time.get_unix_time_from_system()
	restore(save)
	# Small stands beyond the gate leave the bridge approach and lamp posts clear.
	var frames: Array[Transform3D] = []
	for p: Vector3 in [Vector3(-137,0.96,182),Vector3(-142,1.12,180),Vector3(-120,1.08,182),Vector3(-115,.87,179)]:
		var root: Vector3 = _estate.ground(Vector2(p.x,p.z)) - Vector3.UP*.08
		frames.append(Transform3D(Basis(Vector3.UP,p.x).scaled(Vector3.ONE*p.y),root))
	Field.forest(_estate.outside,"GateOrchard","oak",frames,340.)


func data() -> Dictionary:
	return {"removed":_removed.keys(),"planted":_planted.duplicate(true)}


func restore(save: Dictionary) -> void:
	var removed := {}
	var missing: Variant = save.get("removed",[])
	if missing is Array:
		for key in missing:
			if key is String and not key.begins_with("planted:"): removed[key] = true
	var dirty := {}
	for key in _removed.keys()+removed.keys():
		if _removed.has(key) == removed.has(key) or not _trees.has(key): continue
		var stand := _trees[key].stand
		if stand: dirty[stand] = true
	_removed = removed
	for stand: Stand in dirty: _repack(stand)
	var planted: Variant = save.get("planted",{})
	if not planted is Dictionary: planted = {}
	for id: String in _planted.keys():
		if _planted[id] != planted.get(id): _uproot(id)
	for id in planted:
		if not id is String or _planted.has(id): continue
		var row = planted[id]
		if not row is Array or row.size() != 3 or not row.all(_number): continue
		var point := Vector2(float(row[0]),float(row[1]))
		if not Geo.BOUNDS.has_point(point) or _key("planted",point) != id: continue
		_sow(id,point,float(row[2]))


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _key(kind: String, p: Vector2) -> String:
	return "%s:%d:%d" % [kind,roundi(p.x*100.),roundi(p.y*100.)]


func register_batch(kind: String, frames: Array, near: MultiMeshInstance3D, far: MultiMeshInstance3D = null) -> void:
	var stand := Stand.new()
	stand.layers.append(near)
	if far: stand.layers.append(far)
	stand.frames = frames
	var changed := false
	var to_world := near.global_transform
	for local: Transform3D in frames:
		var world := to_world * local
		var id := _key(kind,Vector2(world.origin.x,world.origin.z))
		stand.keys.append(id)
		_index(id,world,stand)
		if _removed.has(id): changed = true
	if changed: _repack(stand)
	near.tree_exiting.connect(_unload.bind(stand),CONNECT_ONE_SHOT)


func _index(id: String, frame: Transform3D, stand: Stand) -> Stem:
	# A streaming replacement can enter one frame before its predecessor exits.
	if _trees.has(id): _forget(_trees[id])
	var tree := Stem.new()
	tree.id = id
	tree.base = frame.origin
	tree.frame = frame
	tree.stand = stand
	_trees[id] = tree
	var cell := _cell(tree.base)
	if not _cells.has(cell): _cells[cell] = []
	_cells[cell].append(tree)
	return tree


func _forget(tree: Stem) -> void:
	var cell := _cell(tree.base)
	_cells[cell].erase(tree)
	if _cells[cell].is_empty(): _cells.erase(cell)
	_trees.erase(tree.id)


func _unload(stand: Stand) -> void:
	for id in stand.keys:
		if _trees.has(id) and _trees[id].stand == stand: _forget(_trees[id])


func _repack(stand: Stand) -> void:
	# Compact both tiers in original order. Hiding by zero scale would leave
	# singular transforms, and hiding only the near tier would revive cut trees.
	var count := 0
	for i in stand.keys.size():
		if _removed.has(stand.keys[i]): continue
		for layer in stand.layers:
			layer.multimesh.set_instance_transform(count,stand.frames[i])
		count += 1
	for layer in stand.layers: layer.multimesh.visible_instance_count = count


static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))


func _near(a: Vector3, b: Vector3, padding: float) -> Array[Stem]:
	var start := _cell(a.min(b)-Vector3.ONE*padding)
	var end := _cell(a.max(b)+Vector3.ONE*padding)
	var found: Array[Stem] = []
	for x in range(start.x,end.x+1):
		for z in range(start.y,end.y+1):
			var cell := Vector2i(x,z)
			if _cells.has(cell): found.append_array(_cells[cell])
	return found


# Reuse the harvest grid for moving animals. Distant canopy and felled
# trunks need no additional collision nodes or physics layers.
func trunks_near(at: Vector3, reach: float) -> Array[Stem]:
	var trunks: Array[Stem] = []
	for tree in _near(at,at,reach):
		if tree.base.distance_squared_to(at)>reach*reach: continue
		if not _removed.has(tree.id) and _mature(tree.id): trunks.append(tree)
	return trunks


# First contact of a horizontal sweep with a harvestable trunk. A zero
# body radius tests sight, while a moving body needs shoulder clearance.
func clear_distance(at: Vector3, heading: Vector3, reach: float, body:=0.) -> float:
	var limit:=reach
	for tree in trunks_near(at+heading*(reach*.5),reach*.5+body+1.2):
		var offset:=(tree.base-at).slide(Vector3.UP)
		var ahead:=heading.dot(offset)
		if ahead<=0.: continue
		var r:=tree.radius()+body
		var chord:=r*r-(offset.length_squared()-ahead*ahead)
		if chord<=0.: continue
		limit=minf(limit,maxf(0.,ahead-sqrt(chord)))
	return limit


func target(origin: Vector3, direction: Vector3, reach: float) -> Dictionary:
	if not origin.is_finite() or not direction.is_finite() or not is_finite(reach): return {}
	if reach <= 0. or direction.is_zero_approx(): return {}
	var ray := direction.normalized()
	var end := origin+ray*reach
	var closest := {}
	var best := INF
	for tree in _near(origin,end,2.):
		if _removed.has(tree.id) or not _mature(tree.id): continue
		# Test the visible bole rather than a bounding box around the foliage.
		var tip := tree.base+tree.frame.basis.y*3.25
		var radius := tree.radius()
		var pair := Geometry3D.get_closest_points_between_segments(origin,end,tree.base,tip)
		if pair[0].distance_squared_to(pair[1]) > radius*radius: continue
		var t := ray.dot(pair[1]-origin)
		if t < 0. or t > reach or t >= best: continue
		best = t
		closest = {"id":tree.id,"position":tree.base,"t":t}
	return closest


func fell(id: String) -> Dictionary:
	if not _trees.has(id) or _removed.has(id) or not _mature(id): return {}
	var tree := _trees[id]
	_fall(tree)
	if tree.stand:
		_removed[id] = true
		_repack(tree.stand)
	else:
		_uproot(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash() ^ Geo.world_plan.world_seed
	var fruit_tree := id.begins_with("oak:") or id.begins_with("planted:")
	return {"wood":clampi(roundi(2.5*tree.frame.basis.y.length()),2,6),
		"sapling":int(rng.randf()<.44),"fruit":int(fruit_tree and rng.randf()<.36)}


func _fall(tree: Stem) -> void:
	var falling := MeshInstance3D.new()
	falling.name = "FallingTree"
	falling.mesh = tree.stand.layers[0].multimesh.mesh if tree.stand else tree.sapling.mesh
	_estate.outside.add_child(falling)
	falling.global_transform = tree.frame
	var axis := tree.frame.basis.x.normalized()
	var tween := falling.create_tween()
	tween.tween_method(func(angle: float):
		falling.global_basis = tree.frame.basis.rotated(axis,angle)
	,0.,PI*.46,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(falling,"scale",Vector3.ONE*.01,.22).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(falling.queue_free)


func plant(position: Vector3) -> bool:
	var p := Vector2(position.x,position.z)
	if not _plantable(p) or rooted(p,SPACING): return false
	_sow(_key("planted",p),p,_now)
	return true


func rooted(point: Vector2, radius := .85) -> bool:
	var at := Vector3(point.x,0.,point.y)
	for tree in _near(at,at,radius):
		if not _removed.has(tree.id) and point.distance_to(Vector2(tree.base.x,tree.base.z)) < radius:
			return true
	return false


func _plantable(p: Vector2) -> bool:
	if not Geo.BOUNDS.has_point(p) or not Geo.playable(p) or Geo.floor_normal(p).y < .86: return false
	if Geo.floor_at(p) <= Geo.LAKE_LEVEL+.4 or Geo.Atlas.water_kind(p) != Geo.Atlas.WATER_NONE: return false
	if not Geo.land_protection(p,2.).is_empty(): return false
	if Geo.Atlas.terrain_weight(p) > .5 and not Meadow.atlas_open(p): return false
	if not _estate.room_at(p).is_empty(): return false
	if Geo.hunt_contains(p):
		if Geo.camp_at(p,25.) >= 0 or Geo.river_surface_contains(p,3.) or p.distance_to(Geo.DRINK)<14.: return false
		if Geo.on_road(p,Geo.HUNT_ROAD,5.) or Geo.on_road(p,Geo.FORD_ROAD,5.): return false
	elif not _estate.protection_at(p,1.4).is_empty(): return false
	if Geo.GROUNDS.has_point(p) and not _estate._meadow_point_open(p): return false
	if _construction and not _construction.nearest(p,2.5).is_empty(): return false
	return true


func _sow(id: String, p: Vector2, birth: float) -> void:
	_planted[id] = [p.x,p.y,birth]
	var root: Vector3 = _estate.ground(p)-Vector3.UP*.04
	var tree := _index(id,Transform3D(Basis(Vector3.UP,(id.hash()%6283)*.001),root),null)
	var sapling := MeshInstance3D.new()
	sapling.name = "PlantedOak"
	sapling.mesh = Field._mesh("oak",false,Vector3.ONE,0.)
	sapling.visibility_range_end = 270.
	_estate.outside.add_child(sapling)
	tree.sapling = sapling
	_grow(tree)


func _uproot(id: String) -> void:
	var tree := _trees[id]
	tree.sapling.hide()
	tree.sapling.queue_free()
	_forget(tree)
	_planted.erase(id)


func _mature(id: String) -> bool:
	return not _planted.has(id) or _now - float(_planted[id][2]) >= GROW_SECONDS


func _grow(tree: Stem) -> void:
	var age := _now-float(_planted[tree.id][2])
	var ratio := lerpf(.19,1.,smoothstep(0.,GROW_SECONDS,age))
	tree.sapling.global_transform = tree.frame.scaled_local(Vector3.ONE*ratio)


func step(delta: float) -> void:
	_now += delta
	_growth_left -= delta
	if _growth_left > 0.: return
	_growth_left = 1.
	for id: String in _planted:
		var tree := _trees[id]
		if tree.sapling.scale.y < .99999: _grow(tree)
