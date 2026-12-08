extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const DISTRICT := preload("res://games/shooter/assets/models/ruin_district.glb")
const Emplacement := preload("res://games/shooter/shooter_emplacement.gd")
const Structure := preload("res://games/shooter/ruin_structure.gd")
const CRATES := preload("res://games/courier/assets/models/market_crates.glb")
const PERK_LABELS := ["疾行饮剂", "快速装填", "双发药剂"]
const GATE_OUTWARD := [Vector3.LEFT, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]
const BELT := 2
var layout: Dictionary
var bounds: Rect2
var gate_points: Array[Vector3] = []
var entry_barriers: Array[Dictionary] = []
var locked_gates: Array[Dictionary] = []
var supply_points: Array[Vector3] = []
var lower_cover: Array[Rect2] = []
var _level_cover := [[], [], []]
var structure := Structure.new()
var navigation := AStar3D.new()
var gate_lights: Array[StandardMaterial3D] = []
var emplacement: Emplacement
var weapon_box_point: Vector3
var deck_height: float
var _ground_nodes := {}
var _deck_nodes := {}
var _waypoint_id := 0

func _init() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://games/shooter/ruin_layout.json"))
	layout = data
	bounds = Structure.footprint(layout.ground)
	structure.configure(layout)
	deck_height = structure.level_height

func _ready() -> void:
	_light_district()
	var architecture:=Landmark.place(self,DISTRICT,Vector3.ZERO)
	for part in architecture.find_children("*","MeshInstance3D",true,false):
		for surface in part.mesh.get_surface_count():
			var paint:=part.mesh.surface_get_material(surface) as StandardMaterial3D
			if paint==null or not paint.resource_name.begins_with("Concrete"): continue
			var weathered:=ShaderMaterial.new()
			weathered.shader=preload("res://games/shooter/assets/ruin_concrete.gdshader")
			weathered.set_shader_parameter("aggregate",preload("res://games/cultivation/assets/yunling_limestone.webp"))
			weathered.set_shader_parameter("base_color",paint.albedo_color)
			part.set_surface_override_material(surface,weathered)
	structure.name = "AngularTerraces"
	add_child(structure)
	for spec: Array in layout.walls + layout.cover + layout.supports:
		lower_cover.append(_footprint(spec))
		_block(spec,0)
	for entry: Array in layout.gates:
		var point:=Vector3(entry[0],0,entry[1])
		var lane := gate_points.size()
		gate_points.append(point)
		_add_gate(point, lane)
	for entry: Array in layout.supplies:
		var point:=Vector3(entry[0],deck_height*float(entry[2]),entry[1])
		supply_points.append(point)
		_solid(point+Vector3.UP*.42,Vector3(1.45,.80,.83))
		var level_cover: Array = lower_cover if entry[2] == 0 else _level_cover[int(entry[2])]
		level_cover.append(Rect2(Vector2(point.x-.73,point.z-.43),Vector2(1.46,.86)))
		_sign("补给站 F  ·  %s P" % PERK_LABELS[supply_points.size() - 1],point+Vector3.UP*1.45,Color("98f4d7"))
	weapon_box_point = Vector3(layout.weapon_box[0], deck_height * 2.0, layout.weapon_box[1])
	Landmark.place(self, CRATES, weapon_box_point, -.18, .84)
	_solid(weapon_box_point + Vector3.UP * .45, Vector3(1.55, .9, 1.25))
	_level_cover[2].append(Rect2(weapon_box_point.x - .78, weapon_box_point.z - .63, 1.56, 1.26))
	_sign("随机军械箱  F", weapon_box_point + Vector3.UP * 1.45, Color("ffd38a"))
	emplacement=Emplacement.new()
	emplacement.name="SecondFloorEmplacement"
	emplacement.position=Vector3(layout.emplacement[0],deck_height,layout.emplacement[1])
	add_child(emplacement)
	_level_cover[1].append(Rect2(emplacement.position.x-.48,emplacement.position.z-.48,.96,.96))
	var entry := Structure.footprint(structure.decks[layout.entry].rect)
	_sign("折线坡道入口", Vector3(entry.get_center().x, 2.0, entry.end.y), Color("ffe4a0"))
	_sign("三层跳水台", structure.jump_tip() + Vector3.UP * 1.25, Color("a4f1ee"))
	for offset: float in [-1,1]:
		_sign("步行上岸", Vector3(offset * (structure.pool.size.x * .5 + .25), 1.05, 0), Color("9cead7"))
	_build_routes()

func spawn() -> Vector3:
	return Vector3(layout.spawn[0],.22,layout.spawn[1])

func _footprint(spec: Array) -> Rect2:
	return Rect2(spec[0]-spec[2]*.5,spec[1]-spec[3]*.5,spec[2],spec[3])

func _block(spec: Array, level: float) -> void:
	_solid(Vector3(spec[0],level+spec[4]*.5,spec[1]),Vector3(spec[2],spec[4],spec[3]))

func _solid(point: Vector3, extent: Vector3) -> StaticBody3D:
	var holder:=StaticBody3D.new()
	holder.position=point
	var shape:=BoxShape3D.new()
	shape.size=extent
	var part:=CollisionShape3D.new()
	part.shape=shape
	holder.add_child(part)
	add_child(holder)
	return holder

func _light_district() -> void:
	var sky_shader:=ShaderMaterial.new()
	sky_shader.shader=preload("res://assets/illustrated_clouds.gdshader")
	sky_shader.set_shader_parameter("zenith",Color("5695be"))
	sky_shader.set_shader_parameter("horizon",Color("deb68a"))
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.sky=Sky.new()
	env.sky.sky_material=sky_shader
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bbced8")
	env.ambient_light_energy=.57
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled=true
	env.fog_light_color=Color("e9c4a2")
	env.fog_density=.0036
	env.fog_sky_affect=.13
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-49,-27,0)
	sun.light_color=Color("fff0ce")
	sun.light_energy=.88
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=104
	add_child(sun)

func _add_gate(point: Vector3, lane: int) -> void:
	var glimmer:=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(3.5,3.0)
	glimmer.mesh=plane
	glimmer.position=point+Vector3(0,1.5,-.24)
	glimmer.rotation.y=PI*.5 if lane in [0,2] else 0.0
	glimmer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.albedo_color=Color("dd52321b")
	glimmer.material_override=material
	gate_lights.append(material)
	add_child(glimmer)
	var barrier:=StaticBody3D.new()
	barrier.name="RiftBarrier%02d" % lane
	barrier.collision_layer=1
	barrier.collision_mask=0
	var collision:=CollisionShape3D.new()
	collision.name="BarrierCollision"
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.34,3.15,3.5) if lane in [0,2] else Vector3(3.5,3.15,.34)
	collision.shape=shape
	collision.position=point+Vector3.UP*1.575
	barrier.add_child(collision)
	add_child(barrier)
	entry_barriers.append({"health":4,"maximum":4,"collision":collision})
	_sign("裂口 %02d" % gate_lights.size(),point+Vector3.UP*3.35,Color("ffc5a6"))

func light_gate(index: int, active: bool) -> void:
	if index < 0 or index >= gate_lights.size():
		return
	var barrier: Dictionary = entry_barriers[index]
	var integrity := float(barrier.health) / float(barrier.maximum)
	var tint := Color("f24a3860") if active else Color("dd52321b")
	tint.a *= lerpf(.12, 1.0, integrity)
	gate_lights[index].albedo_color=tint

func entry_gate_near(point: Vector3, max_distance := 3.5) -> int:
	for index in gate_points.size():
		if gate_points[index].distance_to(point) <= max_distance:
			return index
	return -1

func entry_gate_state(index: int) -> Dictionary:
	if index < 0 or index >= entry_barriers.size():
		return {}
	var barrier: Dictionary = entry_barriers[index]
	return {"health": int(barrier.health), "maximum": int(barrier.maximum)}

func entry_gate_blocked(index: int) -> bool:
	return index >= 0 and index < entry_barriers.size() and int(entry_barriers[index].health) > 0

func entry_gate_attack_position(index: int) -> Vector3:
	if index < 0 or index >= gate_points.size():
		return Vector3.ZERO
	return gate_points[index] + GATE_OUTWARD[index] * 1.18 + Vector3.UP * .08

func entry_gate_spawn_position(index: int, offset := 0.0) -> Vector3:
	if index < 0 or index >= gate_points.size():
		return spawn()
	return gate_points[index] + GATE_OUTWARD[index] * (2.35 + offset) + Vector3.UP * .10

func damage_entry_gate(index: int, amount := 1) -> bool:
	if index < 0 or index >= entry_barriers.size():
		return false
	var barrier: Dictionary = entry_barriers[index]
	if int(barrier.health) <= 0:
		return false
	barrier["health"] = maxi(0, int(barrier.health) - maxi(1, amount))
	if int(barrier.health) == 0:
		var collision := barrier.collision as CollisionShape3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", true)
	light_gate(index, false)
	return int(barrier.health) == 0

func repair_entry_gate(index: int) -> bool:
	if index < 0 or index >= entry_barriers.size():
		return false
	var barrier: Dictionary = entry_barriers[index]
	if int(barrier.health) >= int(barrier.maximum):
		return false
	barrier["health"] = int(barrier.health) + 1
	var collision := barrier.collision as CollisionShape3D
	if is_instance_valid(collision):
		collision.set_deferred("disabled", false)
	light_gate(index, false)
	return true

func reset_entry_gates() -> void:
	for index in entry_barriers.size():
		var barrier: Dictionary = entry_barriers[index]
		barrier["health"] = int(barrier.maximum)
		var collision := barrier.collision as CollisionShape3D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", false)
		light_gate(index, false)

func _sign(text: String, point: Vector3, tint: Color) -> void:
	var label:=Label3D.new()
	label.font=preload("res://assets/ui_font.ttc")
	label.text=text
	label.font_size=33
	label.pixel_size=.008
	label.outline_size=6
	label.modulate=tint
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.position=point
	label.visibility_range_end=47.0
	add_child(label)

func _build_routes() -> void:
	# Reserve headroom under the approach for the tallest monster in the wave roster.
	var entry: Dictionary = structure.decks[layout.entry]
	var entry_area := Structure.footprint(entry.rect)
	var clearance_end := lerpf(entry_area.position.y, entry_area.end.y, inverse_lerp(entry.y[0], entry.y[1], 4.85))
	var street_cover := lower_cover.duplicate()
	street_cover.append(Rect2(entry_area.position.x, clearance_end, entry_area.size.x, entry_area.end.y - clearance_end))
	# The basin joins the courtyard at its two sloped exits.
	for z in range(-30,30,BELT):
		for x in range(-28,30,BELT):
			var point:=Vector2(x,z)
			if not _clear(point,street_cover): continue
			_ground_nodes[Vector2i(x,z)]=_add_waypoint(Vector3(x,structure.basin_height(point),z))
	for cell: Vector2i in _ground_nodes:
		var start: int=_ground_nodes[cell]
		for offset: Vector2i in [Vector2i(BELT,0),Vector2i(0,BELT)]:
			var other:=cell+offset
			if not _ground_nodes.has(other) or not _clear(Vector2(cell+other)*.5,street_cover): continue
			var target: int=_ground_nodes[other]
			if absf(navigation.get_point_position(start).y-navigation.get_point_position(target).y)<=1.10:
				navigation.connect_points(start,target)

	for deck: Dictionary in structure.decks.values():
		_build_deck_routes(deck)
	var gate_specs := {}
	for gate: Dictionary in layout.get("locked_connections", []):
		gate_specs[_connection_key(str(gate.get("a", "")), str(gate.get("b", "")))] = gate
	for ids: Array in layout.connections:
		var a: Dictionary = structure.decks[ids[0]]
		var b: Dictionary = structure.decks[ids[1]]
		var area_a := Structure.footprint(a.rect)
		var area_b := Structure.footprint(b.rect)
		var start := area_a.position.max(area_b.position)
		var end := area_a.end.min(area_b.end)
		var portal_point := structure.deck_point(a, (start + end) * .5)
		var portal := _add_waypoint(portal_point)
		var key := _connection_key(str(ids[0]), str(ids[1]))
		var is_locked: bool = gate_specs.has(key)
		var edges: Array[Vector2i] = []
		edges.append_array(_link_deck(portal, str(ids[0]), not is_locked))
		edges.append_array(_link_deck(portal, str(ids[1]), not is_locked))
		if is_locked:
			var spec: Dictionary = gate_specs[key].duplicate()
			spec["edges"] = edges
			spec["position"] = portal_point
			spec["opened"] = false
			spec["visual"] = _create_locked_gate(spec, portal_point, area_a, area_b)
			locked_gates.append(spec)
	var threshold := Vector2(entry_area.get_center().x, entry_area.end.y)
	var portal := _add_waypoint(structure.deck_point(entry, threshold))
	_link_deck(portal, layout.entry)
	for cell: Vector2i in _ground_nodes:
		if cell.y >= threshold.y and Vector2(cell).distance_to(threshold) <= 3.0:
			navigation.connect_points(portal, _ground_nodes[cell])

func _build_deck_routes(deck: Dictionary) -> void:
	var area := Structure.footprint(deck.rect).grow(-.90)
	var columns := maxi(2, ceili(area.size.x / 1.7) + 1)
	var rows := maxi(2, ceili(area.size.y / 1.7) + 1)
	var grid := {}
	for row in rows:
		for column in columns:
			var x := lerpf(area.position.x, area.end.x, float(column) / (columns - 1))
			var z := lerpf(area.position.y, area.end.y, float(row) / (rows - 1))
			var point := structure.deck_point(deck, Vector2(x,z))
			if not _clear(Vector2(x,z), _deck_cover(point.y)): continue
			var cell := Vector2i(column,row)
			var id := _add_waypoint(point)
			grid[cell] = id
			for offset: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
				var previous := cell + offset
				if not grid.has(previous): continue
				var center := point.lerp(navigation.get_point_position(grid[previous]), .5)
				if _clear(Vector2(center.x,center.z), _deck_cover(center.y)):
					navigation.connect_points(id, grid[previous])
	_deck_nodes[deck.id] = grid.values()

func _deck_cover(height: float) -> Array:
	var level := clampi(roundi(height / deck_height), 0, 2)
	return _level_cover[level] if absf(height - level * deck_height) < .85 else []

func _link_deck(portal: int, deck_id: String, opened := true) -> Array[Vector2i]:
	var point := navigation.get_point_position(portal)
	var edges: Array[Vector2i] = []
	for id: int in _deck_nodes[deck_id]:
		if navigation.get_point_position(id).distance_to(point) < 2.1:
			edges.append(Vector2i(portal, id))
			if opened:
				navigation.connect_points(portal, id)
	return edges

func _connection_key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]

func gate_near(point: Vector3, max_distance := 3.4) -> int:
	for index in locked_gates.size():
		var gate: Dictionary = locked_gates[index]
		var gate_position: Vector3 = gate.position
		if not gate.opened and gate_position.distance_to(point) <= max_distance:
			return index
	return -1

func unlock_gate(index: int) -> bool:
	if index < 0 or index >= locked_gates.size():
		return false
	var gate: Dictionary = locked_gates[index]
	if gate.opened:
		return false
	for edge: Vector2i in gate.edges:
		navigation.connect_points(edge.x, edge.y)
	gate["opened"] = true
	var visual := gate.visual as Node3D
	if is_instance_valid(visual):
		var collision := visual.get_node_or_null("Barrier/BarrierCollision") as CollisionShape3D
		if collision != null:
			collision.set_deferred("disabled", true)
		for part_name in ["EnergyPanel", "Post0", "Post1", "Header", "PurchaseLabel"]:
			var part := visual.get_node_or_null(part_name) as Node3D
			if part != null:
				part.hide()
	return true

func reset_gates() -> void:
	for index in locked_gates.size():
		var gate: Dictionary = locked_gates[index]
		if not gate.opened:
			continue
		for edge: Vector2i in gate.edges:
			navigation.disconnect_points(edge.x, edge.y)
		gate["opened"] = false
		var visual := gate.visual as Node3D
		if not is_instance_valid(visual):
			continue
		var collision := visual.get_node_or_null("Barrier/BarrierCollision") as CollisionShape3D
		if collision != null:
			collision.set_deferred("disabled", false)
		for part_name in ["EnergyPanel", "Post0", "Post1", "Header", "PurchaseLabel"]:
			var part := visual.get_node_or_null(part_name) as Node3D
			if part != null:
				part.show()

func _create_locked_gate(spec: Dictionary, point: Vector3, a: Rect2, b: Rect2) -> Node3D:
	var across_x := is_equal_approx(a.end.x, b.position.x) or is_equal_approx(b.end.x, a.position.x)
	var span := minf(a.size.y, b.size.y) if across_x else minf(a.size.x, b.size.x)
	var gate := Node3D.new()
	gate.name = "BuyableGate_%s" % spec.id
	add_child(gate)
	var blocker := StaticBody3D.new()
	blocker.name = "Barrier"
	var collision := CollisionShape3D.new()
	collision.name = "BarrierCollision"
	var collision_shape := BoxShape3D.new()
	collision_shape.size = Vector3(.32, 3.9, span) if across_x else Vector3(span, 3.9, .32)
	collision.shape = collision_shape
	collision.position = point + Vector3.UP * 1.95
	blocker.add_child(collision)
	gate.add_child(blocker)
	var panel := MeshInstance3D.new()
	panel.name = "EnergyPanel"
	var quad := QuadMesh.new()
	quad.size = Vector2(span * .94, 3.7)
	panel.mesh = quad
	panel.position = point + Vector3.UP * 1.85
	panel.rotation.y = PI * .5 if across_x else 0.0
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shimmer := StandardMaterial3D.new()
	shimmer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shimmer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shimmer.cull_mode = BaseMaterial3D.CULL_DISABLED
	shimmer.albedo_color = Color("67d8e77c")
	shimmer.emission_enabled = true
	shimmer.emission = Color("42b9d8")
	shimmer.emission_energy_multiplier = 1.4
	panel.material_override = shimmer
	gate.add_child(panel)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.name = "Post0" if side < 0.0 else "Post1"
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(.20, 3.95, .20)
		post.mesh = post_mesh
		post.position = point + Vector3.UP * 1.98 + (Vector3.BACK if across_x else Vector3.RIGHT) * span * .5 * side
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var metal := StandardMaterial3D.new()
		metal.albedo_color = Color("c59c55")
		metal.metallic = .72
		metal.roughness = .31
		metal.emission_enabled = true
		metal.emission = Color("60441e")
		metal.emission_energy_multiplier = .45
		post.material_override = metal
		gate.add_child(post)
	var header := MeshInstance3D.new()
	header.name = "Header"
	var header_mesh := BoxMesh.new()
	header_mesh.size = Vector3(span + .28, .18, .22) if not across_x else Vector3(.22, .18, span + .28)
	header.mesh = header_mesh
	header.position = point + Vector3.UP * 3.92
	header.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	header.material_override = post.material_override
	gate.add_child(header)
	var sign := Label3D.new()
	sign.name = "PurchaseLabel"
	sign.font = preload("res://assets/ui_font.ttc")
	sign.text = "%s\nF 开启 · %d 积分" % [spec.label, int(spec.price)]
	sign.font_size = 27
	sign.pixel_size = .008
	sign.outline_size = 5
	sign.modulate = Color("ffe2a3")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = point + Vector3.UP * 4.45
	sign.visibility_range_end = 54.0
	gate.add_child(sign)
	return gate

func _clear(point: Vector2, cover: Array) -> bool:
	for solid: Rect2 in cover:
		if solid.grow(.89).has_point(point): return false
	return true

func _add_waypoint(point: Vector3) -> int:
	_waypoint_id+=1
	navigation.add_point(_waypoint_id,point)
	return _waypoint_id

func route(start: Vector3, goal: Vector3) -> PackedVector3Array:
	var from:=navigation.get_closest_point(start)
	var to:=navigation.get_closest_point(goal)
	return navigation.get_point_path(from,to)
