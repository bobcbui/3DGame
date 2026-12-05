extends Node3D

const RAIL_LAYER := 1 << 4
const LIMESTONE := preload("res://games/cultivation/assets/yunling_limestone.webp")

var decks := {}
var pool: Rect2
var level_height: float
var roof_height: float
var water_height: float
var pool_depth: float
var _basin: Dictionary
var _jump_id: String

func configure(layout: Dictionary) -> void:
	level_height = layout.step
	roof_height = level_height * 2.0
	_jump_id = layout.jump
	_basin = layout.pool
	pool = footprint(_basin.rect)
	water_height = _basin.water
	pool_depth = _basin.bed
	for deck: Dictionary in layout.decks:
		decks[deck.id] = deck

func _ready() -> void:
	_build_ground()
	_build_decks()
	_build_pool()

static func footprint(points: Array) -> Rect2:
	return Rect2(points[0], points[1], points[2] - points[0], points[3] - points[1])

func deck_point(deck: Dictionary, point: Vector2) -> Vector3:
	var bounds := footprint(deck.rect)
	var height := lerpf(deck.y[0], deck.y[1], inverse_lerp(bounds.position.y, bounds.end.y, point.y))
	return _xz(point, height)

func jump_tip() -> Vector3:
	var edge: Dictionary = decks[_jump_id]
	var bounds := footprint(edge.rect)
	return deck_point(edge, Vector2(bounds.get_center().x, bounds.position.y))

func is_wading(location: Vector3) -> bool:
	return location.y < water_height + .025 and pool.grow(-.10).has_point(Vector2(location.x, location.z))

func basin_height(point: Vector2) -> float:
	return _inside_height(point) if pool.has_point(point) else 0.0

func _inside_height(point: Vector2) -> float:
	var bank := clampf(inverse_lerp(_basin.ramp_start, pool.size.x * .5, absf(point.x)), 0, 1)
	var width: float = _basin.ramp_half_width
	var through_exit := 1.0 - smoothstep(width - 1.0, width, absf(point.y))
	return lerpf(pool_depth, 0, bank * through_exit)

func _build_ground() -> void:
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := pool.position.x
	var right := pool.end.x
	var north := pool.position.y
	var south := pool.end.y
	_flat(ground, Rect2(-68, -68, 136, north + 68), 0)
	_flat(ground, Rect2(-68, south, 136, 68 - south), 0)
	_flat(ground, Rect2(-68, north, left + 68, pool.size.y), 0)
	_flat(ground, Rect2(right, north, 68 - right, pool.size.y), 0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/shooter/assets/ruin_ground.gdshader")
	paint.set_shader_parameter("stone", LIMESTONE)
	_surface("CourtyardGround", ground, paint)

func _build_decks() -> void:
	var floor_mesh := SurfaceTool.new()
	floor_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	for deck: Dictionary in decks.values():
		var bounds := footprint(deck.rect)
		_quad(floor_mesh, deck_point(deck,bounds.position),
			deck_point(deck,Vector2(bounds.end.x,bounds.position.y)),
			deck_point(deck,Vector2(bounds.position.x,bounds.end.y)), deck_point(deck,bounds.end))
		var segments: Dictionary = deck.rails
		for edge: String in segments:
			var axis := Vector2.DOWN if edge in ["west", "east"] else Vector2.RIGHT
			var start := _edge_origin(bounds, edge)
			for interval: Array in segments[edge]:
				var a := deck_point(deck, start + axis * float(interval[0]))
				var b := deck_point(deck, start + axis * float(interval[1]))
				_quad(rails, a, a + Vector3.UP * .95, b, b + Vector3.UP * .95)
	_collision("TerraceWalkSurfaces", floor_mesh, 1)
	_collision("TerraceHandrails", rails, RAIL_LAYER)

func _edge_origin(bounds: Rect2, edge: String) -> Vector2:
	match edge:
		"west": return Vector2(bounds.position.x, 0)
		"east": return Vector2(bounds.end.x, 0)
		"north": return Vector2(0, bounds.position.y)
		_: return Vector2(0, bounds.end.y)

func _build_pool() -> void:
	var basin := SurfaceTool.new()
	basin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := floori(pool.position.x)
	var right := ceili(pool.end.x)
	var north := floori(pool.position.y)
	var south := ceili(pool.end.y)
	for z in range(north, south):
		for x in range(left, right):
			_quad(basin, _bed(x,z), _bed(x+1,z), _bed(x,z+1), _bed(x+1,z+1))
		_retaining_wall(basin, _bed(left,z), _bed(left,z+1))
		_retaining_wall(basin, _bed(right,z+1), _bed(right,z))
	for x in range(left, right):
		_retaining_wall(basin, _bed(x+1,north), _bed(x,north))
		_retaining_wall(basin, _bed(x,south), _bed(x+1,south))
	var tile := ShaderMaterial.new()
	tile.shader = preload("res://games/shooter/assets/ruin_concrete.gdshader")
	tile.set_shader_parameter("aggregate", LIMESTONE)
	tile.set_shader_parameter("base_color", Color("587676"))
	_surface("RecessedBasin", basin, tile)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	_flat(water, pool.grow(-.015), water_height)
	var surface := MeshInstance3D.new()
	surface.name = "PoolWater"
	surface.mesh = water.commit()
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ripple := ShaderMaterial.new()
	ripple.shader = preload("res://games/shooter/assets/ruin_pool.gdshader")
	surface.material_override = ripple
	add_child(surface)

func _retaining_wall(mesh: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var top_a := Vector3(a.x,0,a.z)
	var top_b := Vector3(b.x,0,b.z)
	if a.y < 0:
		mesh.add_vertex(a)
		mesh.add_vertex(top_a)
		mesh.add_vertex(b)
	if b.y < 0:
		mesh.add_vertex(top_a)
		mesh.add_vertex(top_b)
		mesh.add_vertex(b)

func _bed(x: int, z: int) -> Vector3:
	var point := Vector2(x,z)
	return _xz(point, _inside_height(point))

func _xz(point: Vector2, y := 0.0) -> Vector3:
	return Vector3(point.x, y, point.y)

func _flat(mesh: SurfaceTool, bounds: Rect2, y: float) -> void:
	_quad(mesh, _xz(bounds.position,y), _xz(Vector2(bounds.end.x,bounds.position.y),y),
		_xz(Vector2(bounds.position.x,bounds.end.y),y), _xz(bounds.end,y))

func _quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for vertex: Vector3 in [a,b,c,b,d,c]:
		mesh.add_vertex(vertex)

func _surface(title: String, geometry: SurfaceTool, paint: Material) -> void:
	geometry.generate_normals()
	var surface := MeshInstance3D.new()
	surface.name = title
	surface.mesh = geometry.commit()
	surface.material_override = paint
	add_child(surface)
	add_child(_body(title + "Collision", surface.mesh.get_faces(), 1))

func _collision(title: String, geometry: SurfaceTool, layer: int) -> void:
	add_child(_body(title, geometry.commit().get_faces(), layer))

func _body(title: String, faces: PackedVector3Array, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	return body
