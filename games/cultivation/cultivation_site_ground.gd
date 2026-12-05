extends RefCounted
## Ground-following patches use concentric samples so a long patch still follows a sloping path.
const View := preload("res://games/cultivation/cultivation_chapter_view.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const BEACON_POOL := Vector2(-65.6, -58.8)
const FORGE_YARD := Vector2(-38, 25.5)

static func patch(world: Node3D, parent: Node3D, title: String, center: Vector2, radii: Vector2, angle: float, paint: Material, lift := 0.046) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_patch(surface,world,parent,center,radii,angle,lift,5,48,0)
	var model := View._mesh(parent, surface.commit(), Vector3.ZERO, paint)
	model.name = title
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model

static func _append_patch(surface: SurfaceTool, world: Node3D, parent: Node3D, center: Vector2,
		radii: Vector2, angle: float, lift: float, rings: int, sides: int, first: int) -> void:
	for ring in range(rings + 1):
		var radius := float(ring) / rings
		for side in sides:
			var theta := TAU * side / sides
			var bank := 1.0 + .095 * sin(3.0 * theta + .4) + .075 * cos(5.0 * theta - .6)
			var offset := (Vector2.from_angle(theta) * radii * bank * radius).rotated(angle)
			var point := center + offset
			surface.set_uv(offset)
			surface.set_uv2(Vector2(radius, 0))
			surface.set_normal(Vector3.UP)
			var height: float = world.road_height_at(point.x, point.y)
			surface.add_vertex(parent.to_local(Vector3(point.x, height + lift, point.y)))
	for ring in rings:
		for side in sides:
			var a := first + ring * sides + side
			var b := first + ring * sides + (side + 1) % sides
			if ring > 0:
				for index: int in [a, b, b + sides]:
					surface.add_index(index)
			for index: int in [a, b + sides, a + sides]:
				surface.add_index(index)

static func canopy_floor(world: Node3D, trees: PackedVector4Array) -> void:
	if trees.is_empty():
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in trees.size():
		var tree := trees[i]
		_append_patch(surface,world,world,Vector2(tree.x,tree.y),Vector2(1.0,.85)*tree.w,
				tree.x,.038,3,14,i*56)
	var floor_mesh := View._mesh(world,surface.commit(),Vector3.ZERO,soil(Color("706849"),Color("9b935e")))
	floor_mesh.name = "WoodlandSoil"
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func soil(dark: Color, light: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/cultivation/assets/worn_ground.gdshader")
	paint.set_shader_parameter("earth",dark)
	paint.set_shader_parameter("grit",light)
	return paint

static func position_on(world: Node3D, parent: Node3D, at: Vector2, lift := 0.0) -> Vector3:
	return parent.to_local(Vector3(at.x, world.road_height_at(at.x, at.y) + lift, at.y))

static func dress_yards(world: Node3D) -> void:
	var yard := Node3D.new()
	yard.name = "WorkshopGround"
	world.add_child(yard)
	var path := soil(Color("866b51"), Color("c0a480"))
	patch(world, yard, "KilnFootpath", FORGE_YARD + Vector2(1.45, .92), Vector2(2.65, .71), .50, path)
	patch(world, yard, "CoalAsh", FORGE_YARD, Vector2(2.12, 1.46), .1, soil(Color("4c4641"), Color("998875")), .058)
	var baked := View._paint(Color("a1644e"))
	var coal := View._paint(Color("423c39"))
	for i in 13:
		var theta := i * 2.4
		var site := FORGE_YARD + Vector2.from_angle(theta) * Vector2(1.97, 1.25) * (.67 + .11 * (i % 4))
		var fragment := View._drum(yard, position_on(world, yard, site, .075), .08 + .014 * (i % 3), .11, .072, baked if i % 3 else coal, 5)
		fragment.scale.x = 1.6
		fragment.rotation.y = theta
	Field.place(yard, Field.Model.CRATE, position_on(world, yard, FORGE_YARD + Vector2(3.45, 1.42)), Vector3.ONE * .68, .26)
	var fire := position_on(world,yard,FORGE_YARD+Vector2(2.23,1.31))
	View._drum(yard,fire+Vector3.UP*.33,.18,.24,.66,coal,12)
	View._drum(yard,fire+Vector3.UP*.72,.37,.18,.16,baked,16)
	View._drum(yard,fire+Vector3.UP*.81,.30,.30,.024,coal,16)
	var ember := View._paint(Color("e29256"),true)
	for i in 7:
		var offset := Vector3(cos(i*2.4),0,sin(i*2.4))*.17
		View._drum(yard,fire+offset+Vector3.UP*.83,.043,.058,.045,ember if i%3==0 else coal,6)
	var herb := Sect.PHARMACIST
	patch(world, yard, "HerbalistsWalk", herb + Vector2(-.76,-.30), Vector2(1.65,.59), .24, soil(Color("7f7657"), Color("b6a982")))
	var leaf := View._paint(Color("859358"))
	for i in 11:
		var site := herb + Vector2(-1.53 + .146*i, -.36 + .22*sin(3.2*i))
		var blade := View._drum(yard,position_on(world,yard,site,.063),.055,.044,.018,leaf,5)
		blade.scale.z = 2.3
		blade.rotation.y = i*2.4
	var bench := position_on(world,yard,herb+Vector2(-.74,-1.12))
	var wood := View._paint(Color("826647"))
	for x: float in [-.42,.42]:
		View._box(yard,bench+Vector3(x,.33,0),Vector3(.095,.66,.25),wood)
	View._box(yard,bench+Vector3.UP*.67,Vector3(1.12,.10,.44),wood)
	View._drum(yard,bench+Vector3.UP*.77,.14,.10,.14,View._paint(Color("78827a")),14)
