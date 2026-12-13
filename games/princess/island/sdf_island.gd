extends Node3D
## A walkable landmark in the estate lake. Lighting, water, the horizon and
## the day/night cycle belong to the surrounding world.

signal progress_changed(percent: float, detail: String)

const Models := preload("res://engine/geometry/model_pipeline.gd")
const Surfaces := Models.Surfaces
const Recipe := Models.Recipe
const Terrain := preload("res://games/princess/island/island_terrain.gd")
const Grove := preload("res://games/princess/island/island_grove.gd")
const Meadow := preload("res://games/princess/island/island_meadow.gd")
const Avatar := preload("res://games/princess/island/hybrid_avatar.gd")

const Facade := preload("res://games/princess/island/island_keep.gdshader")
enum Finish { STONE, PLASTER, ROOF, DOOR, LANTERN, JOINERY }
const FINISHES := {
	"SDFCourtyardFloor": Finish.STONE,
	"SDFGardenWall": Finish.STONE,
	"SDFCottageWalls": Finish.PLASTER,
	"SDFTiledRoof": Finish.ROOF,
	"SDFDoorLeaf": Finish.DOOR,
	"SDFGateSconce": Finish.LANTERN,
}
const STONE := Color("#c6b698")
const WOOD := Color("#70432d")
const TILE := Color("#455670")
const GOLD := Color("#d6ac68")

var models := Models.new()
var base_height := Terrain.FOUNDATION
var terrain: Terrain
var grass: ShaderMaterial
var gate_doors: Array[Dictionary] = []
var hall_doors: Array[Dictionary] = []
var people: Array[Dictionary] = []
var _residents: Array[Avatar] = []
var _active := false
var _gate_open := false
var _hall_open := false

func build(field: Terrain, show_progress: bool) -> void:
	terrain = field
	progress_changed.emit(8.0, "正在生成漂游岛草坡与花径")
	if show_progress: await get_tree().process_frame
	terrain.build_surface(self)
	progress_changed.emit(48.0, "正在以 SDF 生成漂游小院与青瓦屋顶")
	if show_progress:
		await get_tree().process_frame
	await _build_homestead(show_progress)
	progress_changed.emit(69.0, "正在生成林木、礁石与庭院")
	if show_progress:
		await get_tree().process_frame
	var clearings := Grove.populate(self, terrain)
	terrain.shade_clearings(clearings)
	progress_changed.emit(76.0, "正在铺设草甸与野花")
	if show_progress: await get_tree().process_frame
	grass = Meadow.populate(self, terrain, clearings)
	progress_changed.emit(84.0, "正在生成角色与屋内陈设")
	if show_progress:
		await get_tree().process_frame
	await _build_people_and_furnishings(show_progress)
	progress_changed.emit(95.0, "正在整理碰撞与互动入口")
	if show_progress:
		await get_tree().process_frame

func follow_player(delta: float, at: Vector3) -> void:
	var near := at.distance_squared_to(global_position) < 34.0 * 34.0
	if not near and not _active: return
	grass.set_shader_parameter("footsteps", at)
	for resident: Avatar in _residents:
		if near != _active: resident.visible = near
		if near: resident.animate(delta)
	_active = near

func nearest_interaction(position: Vector3) -> Dictionary:
	var choices: Array[Dictionary] = [
		{"id": "gate", "name": "小院木门", "position": Vector3(0, base_height, Terrain.GATE_Z), "radius": 2.8},
		{"id": "hall", "name": "大厅", "position": Vector3(0, base_height, Terrain.HOUSE.end.y), "radius": 2.8},
		{"id": "bed", "name": "自己的房间", "position": Vector3(-2.6, base_height, -9.45), "radius": 1.8},
	]
	for person: Dictionary in people:
		choices.append({"id": "npc", "name": str(person.name), "title": str(person.title), "line": str(person.line),
			"position": person.position, "radius": 1.9})
	var best: Dictionary = {}
	var best_distance := INF
	for choice: Dictionary in choices:
		var d := Vector2(position.x - choice.position.x, position.z - choice.position.z).length()
		if d <= float(choice.radius) and d < best_distance:
			best = choice
			best_distance = d
	return best

func interact(target: Dictionary) -> String:
	var id := str(target.get("id", ""))
	if id == "gate":
		_gate_open = not _gate_open
		_animate_pair(gate_doors, _gate_open, 1.25)
		return "小院木门已%s" % ("推开" if _gate_open else "合上")
	if id == "hall":
		_hall_open = not _hall_open
		_animate_pair(hall_doors, _hall_open, 1.38)
		return "大厅门已%s" % ("推开" if _hall_open else "关上")
	if id == "bed":
		return "这是你在漂游岛的房间，窗边可以看见湖畔城堡。"
	if id == "npc":
		return "%s · %s：%s" % [str(target.name), str(target.title), str(target.line)]
	return "这里没有可交互的物件"

# Dimensions below are relative to the finished courtyard, not the ground
# under its foundation. The door pivots and the map use the same plan.
func _build_homestead(show_progress: bool) -> void:
	var level := Terrain.GATE_SILL
	var yard := Vector3(0, level, Terrain.COURT.get_center().y)
	_add_field(self, "SDFCourtyardFloor", _box(Vector3(0,-.44,0), Vector3(Terrain.COURT.size.x,.88,Terrain.COURT.size.y), .055),
		AABB(Vector3(-7.55,-1.12,-7.55), Vector3(15.1,1.36,15.1)), .36, STONE, true, yard)
	var trim := Joinery.new()
	var wall := [_box(Vector3(0,.09,-7.1), Vector3(14.5,.56,.37), .045)]
	for side: float in [-1,1]:
		wall.append(_box(Vector3(side*7.1,.09,0),Vector3(.37,.56,14.4),.045))
		wall.append(_box(Vector3(side*4.35,.09,7.1),Vector3(5.72,.56,.37),.045))
		trim.rail(Vector3(side*7.1,1.0,-4.0), Vector3(.14,.17,14.4))
		trim.rail(Vector3(side*4.35,1.0,Terrain.GATE_Z), Vector3(5.72,.17,.14))
		for i in 9:
			trim.beam(Vector3(side*7.1,.69,Terrain.GATE_Z-i*1.775), Vector3(.22,.97,.22))
		for i in range(1,4):
			trim.beam(Vector3(side*(1.6+i*1.375),.69,Terrain.GATE_Z), Vector3(.22,.97,.22))
	trim.rail(Vector3(0,1.0,-11.1), Vector3(14.4,.17,.14))
	_add_field(self,"SDFGardenWall",{"op":"union","children":wall},
		AABB(Vector3(-7.6,-.45,-7.6),Vector3(15.2,1.05,15.2)),.185,STONE,true,yard)
	progress_changed.emit(54.0, "正在搭建小院木门与廊灯")
	if show_progress: await get_tree().process_frame
	var gate := Vector3(0,level,Terrain.GATE_Z)
	_build_door_pair(gate_doors,"SDFGardenGate",gate-Vector3.RIGHT*1.45,gate+Vector3.RIGHT*1.45,1.45,2.34,WOOD)
	for side: float in [-1,1]:
		var post := Vector3(side*1.62,1.3,Terrain.GATE_Z)
		trim.beam(post,Vector3(.36,2.7,.36))
		trim.beam(post+Vector3.UP*.78,Vector3(.52,.13,.53),GOLD)
		trim.beam(post+Vector3(-side*.28,.95,0),Vector3(.13,.97,.18),WOOD,side*.78)
		_lantern(gate+Vector3(side*1.62,1.68,.39),trim)
	trim.beam(Vector3(0,2.59,Terrain.GATE_Z),Vector3(4.48,.24,.49))
	_roof(gate+Vector3.UP*2.66,2.35,.95,.84,trim)
	# Short curtain above the moving leaves. The threshold remains clear.
	for i in 5:
		var cloth := Vector3((i-2)*.536,2.425,Terrain.GATE_Z+.34)
		trim.beam(cloth,Vector3(.516,.34,.046),Color("#384f7c"))
		trim.beam(cloth+Vector3(0,-.133,.028),Vector3(.508,.023,.018),GOLD)
	# Backing for the shared world label, just in front of the gable trim.
	var sign_at := Vector3(0,0,Terrain.GATE_Z)+Terrain.GATE_SIGN_OFFSET
	trim.beam(sign_at-Vector3.BACK*.125,Vector3(1.54,.49,.105),Color("#40271b"))
	for side: float in [-1,1]:
		trim.beam(sign_at+Vector3(0,side*.216,-.067),Vector3(1.48,.026,.021),GOLD)
	progress_changed.emit(59.0, "正在搭建漂游小院主屋")
	if show_progress: await get_tree().process_frame
	var home := Terrain.HOUSE.get_center()
	var origin := Vector3(home.x,level,home.y)
	_build_house(origin,trim)
	trim.finish(self, level, models)
	progress_changed.emit(65.0, "正在布置大厅和卧室")
	if show_progress: await get_tree().process_frame
	_furnish(yard)

func _build_house(origin: Vector3, trim: Joinery) -> void:
	var half := Terrain.HOUSE.size*.5
	var height := 4.24
	var walls := [
		_box(Vector3(0,4.93,0),Vector3(9.95,1.66,7.76),.062),
		_box(Vector3(0,2.06,-half.y),Vector3(half.x*2,4.36,.4),.045),
		_box(Vector3(0,3.50,half.y),Vector3(2.32,1.48,.4),.045),
	]
	var door := origin+Vector3.BACK*half.y
	for side: float in [-1,1]:
		walls.append(_box(Vector3(side*half.x,2.06,0),Vector3(.4,4.36,half.y*2),.045))
		walls.append(_box(Vector3(side*(half.x+1.03)*.5,2.06,half.y),Vector3(half.x-1.03,4.36,.4),.045))
		for z: float in [Terrain.HOUSE.position.y,Terrain.HOUSE.end.y]:
			for x: float in [1.15,4.78]:
				trim.beam(Vector3(side*x,2.12,z),Vector3(.24,4.28,.55))
			trim.beam(Vector3(side*4.12,3.55,z),Vector3(.15,1.68,.52),WOOD,-side*.82)
			trim.beam(Vector3(side*2.92,.98,z),Vector3(1.94,.17,.86))
		trim.beam(Vector3(side*half.x,2.12,origin.z),Vector3(.54,height,.24))
		for y: float in [.62,3.08,4.12]:
			trim.beam(Vector3(side*half.x,y,origin.z),Vector3(.55,.19,8.3))
			if y>3 or side<0:
				trim.beam(Vector3(0,y,origin.z+side*half.y),Vector3(10.2,.19,.56))
		trim.beam(Vector3(side*3.07,.62,door.z),Vector3(3.94,.19,.56))
		trim.beam(Vector3(side*2.92,1.06,door.z+.44),Vector3(1.76,.21,.34),Color("#85452d"))
		trim.beam(Vector3(side*2.92,1.155,door.z+.44),Vector3(1.85,.07,.39))
		_lantern(door+Vector3(side*1.46,2.18,.44),trim)
	_add_field(self,"SDFCottageWalls",{"op":"union","children":walls},
		AABB(Vector3(-5.32,-.38,-4.25),Vector3(10.64,6.58,8.5)),.22,Color("#edd6b1"),true,origin)
	_build_door_pair(hall_doors,"SDFHallDoors",door-Vector3.RIGHT,door+Vector3.RIGHT,1.0,2.72,WOOD)
	_gallery(door-Vector3.UP*Terrain.GATE_SILL,trim)
	_roof(origin+Vector3.UP*5.68,5.65,4.51,2.58,trim)
	_roof(door+Vector3(0,2.99,.68),1.93,1.02,.92,trim)
	var chimney := Vector3(3.48,6.06,origin.z-1.48)
	trim.beam(chimney,Vector3(.88,2.65,.92),Color("#bb9c79"))
	trim.beam(chimney+Vector3.UP*1.28,Vector3(1.16,.24,1.18),TILE)
	trim.beam(chimney+Vector3.UP*1.56,Vector3(.93,.2,.95),WOOD)

func _gallery(front: Vector3, trim: Joinery) -> void:
	# Architectural trim shares the existing MultiMesh. The floor below stays walkable.
	trim.beam(front+Vector3(0,3.40,.68),Vector3(9.86,.17,1.53))
	for h: float in [3.56,4.49]:
		trim.beam(front+Vector3(0,h,1.41),Vector3(9.70,.10,.13))
	for i in range(-18,19):
		trim.beam(front+Vector3(i*.261,4.02,1.41),Vector3(.072,.96,.074))
	for side: float in [-1,1]:
		trim.beam(front+Vector3(side*4.78,4.50,1.39),Vector3(.18,2.31,.18))
		trim.beam(front+Vector3(side*4.78,4.49,.79),Vector3(.10,.11,1.26))
		for x: float in [1.05,4.65]:
			trim.beam(front+Vector3(side*x,4.50,.23),Vector3(.19,2.36,.23))
		trim.beam(front+Vector3(side*2.92,4.43,1.48),Vector3(1.93,.23,.32),Color("#8d4d35"))
		trim.beam(front+Vector3(side*2.92,4.53,1.48),Vector3(2.01,.057,.38))
	for i in 5:
		trim.beam(front+Vector3(0,3.32-i*.109,.28+i*.333),Vector3(10.43,.129,.387),TILE)
	for i in range(-14,15):
		trim.beam(front+Vector3(i*.36,2.81,1.54),Vector3(.134,.138,.49))
	for h: float in [5.46,5.67]:
		trim.beam(front+Vector3(0,h,.44),Vector3(10.76,.169,.53))
	trim.beam(front+Vector3(0,4.55,.21),Vector3(1.84,1.87,.157),Color("#855331"))
	for i in range(-3,4):
		trim.beam(front+Vector3(i*.26,4.55,.30),Vector3(.045,1.85,.047))

func _roof(origin: Vector3, width: float, depth: float, rise: float, trim: Joinery) -> void:
	var step := .195 if width>3 else .115
	var gable := {"op":"gable","half_width":width,"half_depth":depth,"rise":rise}
	var extents := Vector3(width,.0,depth)+Vector3.ONE*step*1.6
	_add_field(self,"SDFTiledRoof",gable,AABB(-extents,extents*2+Vector3.UP*rise),step,TILE,true,origin)
	var base := origin-Vector3.UP*Terrain.GATE_SILL
	trim.beam(base+Vector3.UP*rise,Vector3(.23,.19,depth*2+.3),TILE)
	for side: float in [-1,1]:
		trim.beam(base+Vector3(side*(width-.08),0,0),Vector3(.21,.23,depth*2+.25))
		var face := base+Vector3.BACK*side*depth
		trim.beam(face,Vector3(width*2,.22,.17))
		if width<3.0:
			trim.beam(face+Vector3.UP*rise*.5,Vector3(.16,rise,.17))
		for end: float in [-1,1]:
			trim.beam(face+Vector3(end*width*.5,rise*.5,0),Vector3(Vector2(width,rise).length()+.26,.19,.24),
				WOOD,-end*atan2(rise,width))
			if width>3:
				trim.beam(face+Vector3(end*1.59,.90,0),Vector3(.17,1.80,.17))
				trim.beam(face+Vector3(end*2.60,.58,0),Vector3(.16,2.45,.17),WOOD,end*1.07)

func _lantern(position: Vector3, trim: Joinery) -> void:
	var light := OmniLight3D.new()
	light.position = position+Vector3.BACK*.23
	light.light_color = Color("#ffd294")
	light.light_energy = .34
	light.omni_range = 4.4
	add_child(light)
	_add_field(self,"SDFGateSconce",_box(Vector3.ZERO,Vector3(.23,.42,.22),.06),
		AABB(Vector3(-.2,-.3,-.2),Vector3(.4,.6,.4)),.055,GOLD,false,position)
	for sign_y: float in [-1,1]:
		trim.beam(position-Vector3.UP*Terrain.GATE_SILL+Vector3(0,sign_y*.21,-.07),Vector3(.31,.08,.45))

# All rails, posts, window sills and trusses share one beveled SDF profile.
class Joinery:
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var fence := StaticBody3D.new()

	func rail(center: Vector3, size: Vector3) -> void:
		beam(center,size)
		var hit := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		hit.shape = box
		hit.position = center
		fence.add_child(hit)

	func beam(center: Vector3, size: Vector3, tint := WOOD, roll := 0.0) -> void:
		frames.append(Transform3D(Basis(Vector3.BACK,roll).scaled_local(size),center))
		colors.append(tint)

	func finish(parent: Node3D, level: float, pipeline: Models) -> MultiMeshInstance3D:
		fence.position.y = level
		fence.name = "GardenRailings"
		parent.add_child(fence)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = pipeline.resolve({"op":"rounded_box","size":Vector3.ONE,"rounding":.06,"palette":"solid"},
			AABB(-Vector3.ONE*.88,Vector3.ONE*1.76),.445)
		batch.instance_count = frames.size()
		for i in frames.size():
			batch.set_instance_transform(i,frames[i])
			batch.set_instance_custom_data(i,colors[i])
		var node := MultiMeshInstance3D.new()
		node.name = "SDFCottageJoinery"
		node.position.y = level
		node.multimesh = batch
		node.material_override = Surfaces.npr(Facade, {"kind": Finish.JOINERY})
		parent.add_child(node)
		return node

# Use the floor as the datum for furniture, including its collision.
func _furnish(origin: Vector3) -> void:
	var bed := origin + Vector3(-2.6, 0, -5.45)
	_add_field(self, "SDFBedroomBedFrame", {"op": "union", "children": [
		_box(Vector3(0,.24,0), Vector3(1.86,.33,2.10), .06),
		_box(Vector3(0,.55,-1.03), Vector3(1.90,1.10,.14), .055),
		_box(Vector3(0,.08,0), Vector3(1.65,.16,1.90), .04),
	]}, AABB(Vector3(-1.08,-.1,-1.19),Vector3(2.16,1.32,2.36)), .068, WOOD, true, bed)
	_add_field(self, "SDFQuilt", _box(Vector3(0,.49,.045),Vector3(1.80,.23,1.98),.11),
		AABB(Vector3(-1,.30,-1.06),Vector3(2,.42,2.21)), .055, Color("#78b5b2"), true, bed)
	for side: float in [-1,1]:
		_add_field(self, "SDFPillow", _box(Vector3.ZERO,Vector3(.71,.16,.43),.075),
			AABB(Vector3(-.43,-.14,-.28),Vector3(.86,.28,.56)), .044, Color("#ffefd3"), false,
			bed+Vector3(.43*side,.65,-.67))
	_table("SDFBedroomDesk",origin+Vector3(2.70,0,-5.5),Vector2(1.55,.76),.75)
	_table("SDFHallTable",origin+Vector3(.2,0,-2.6),Vector2(1.82,.87),.77)

func _table(title: String, base: Vector3, size: Vector2, top: float) -> void:
	var pieces := [_box(Vector3.UP*(top-.046),Vector3(size.x,.092,size.y),.022)]
	for x: float in [-1,1]:
		var along := x*(size.x*.5-.12)
		for z: float in [-1,1]:
			pieces.append(_box(Vector3(along,.35,z*(size.y*.5-.11)),Vector3(.10,.70,.10),.02))
		pieces.append(_box(Vector3(along,top-.12,0),Vector3(.09,.11,size.y-.15),.018))
	var extent := Vector3(size.x+.16,top+.16,size.y+.16)
	_add_field(self,title,{"op":"union","children":pieces},
		AABB(Vector3(-extent.x*.5,-.08,-extent.z*.5),extent),.047,Color("#966344"),true,base)

func _build_people_and_furnishings(show_progress: bool) -> void:
	var characters: Array[Dictionary] = [
		{"name": "埃德蒙", "title": "国王", "line": "沿着花径走到南岸，就能看见湖畔城堡。", "position": Vector3(-4.5, base_height + 0.755, -2.6),
			"gender": "male", "skin_color": "#e6c8b0", "hair_color": "#75624c", "eye_color": "#6c7f8d", "outfit_color": "#4e617d", "body_height": 57.0},
		{"name": "伊莎贝拉", "title": "王后", "line": "欢迎回家，窗边能看到整座岛。", "position": Vector3(4.4, base_height + 0.755, -2.5),
			"gender": "female", "skin_color": "#f1d6c6", "hair_color": "#b58358", "eye_color": "#6886a7", "outfit_color": "#8a667e", "body_height": 52.0},
		{"name": "托马斯", "title": "管家", "line": "你的房间在大厅西侧，按 F 可以推门。", "position": Vector3(3.1, base_height + 0.755, -5.9),
			"gender": "male", "skin_color": "#edcfb3", "hair_color": "#554e49", "eye_color": "#786a59", "outfit_color": "#475552", "body_height": 54.0},
	]
	for index in characters.size():
		var person: Dictionary = characters[index]
		var avatar := Avatar.new()
		avatar.name = str(person.name)
		avatar.position = person.position
		avatar.rotation.y = atan2(person.position.x, person.position.z - 3.1)
		add_child(avatar)
		avatar.build(person)
		avatar.visible = false
		people.append(person)
		_residents.append(avatar)
		if show_progress and index < characters.size() - 1:
			progress_changed.emit(86.0 + float(index + 1) * 3.0, "正在生成小院居民外观")
			await get_tree().process_frame

func _build_door_pair(array: Array[Dictionary], prefix: String, left: Vector3, right: Vector3,
		leaf_width: float, leaf_height: float, tint: Color) -> void:
	for data: Dictionary in [{"name": prefix + "Left", "position": left, "hand": -1.0},
		{"name": prefix + "Right", "position": right, "hand": 1.0}]:
		var pivot := Node3D.new()
		pivot.name = str(data.name)
		pivot.position = data.position
		add_child(pivot)
		var field := {"op": "rounded_box", "offset": Vector3(-float(data.hand) * leaf_width * 0.5,
			leaf_height * 0.5, 0), "size": Vector3(leaf_width, leaf_height, 0.28), "rounding": 0.05,
			"palette": "stone", "color": tint}
		_add_field(pivot, "SDFDoorLeaf", field,
			AABB(Vector3(minf(0, -float(data.hand) * leaf_width) - 0.08, -0.08, -0.20), Vector3(leaf_width + 0.16, leaf_height + 0.16, 0.40)), 0.07, tint, false)
		var body := StaticBody3D.new()
		body.name = "DoorCollision"
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(leaf_width, leaf_height, 0.3)
		collision.shape = box
		collision.position = Vector3(-float(data.hand) * leaf_width * 0.5, leaf_height * 0.5, 0)
		body.add_child(collision)
		pivot.add_child(body)
		array.append({"pivot": pivot, "collision": collision, "hand": float(data.hand)})

func _animate_pair(array: Array[Dictionary], opening: bool, angle: float) -> void:
	for door: Dictionary in array:
		var pivot := door.pivot as Node3D
		var collision := door.collision as CollisionShape3D
		collision.set_deferred("disabled", opening)
		var goal := angle * float(door.hand) * (-1.0 if opening else 0.0)
		if door.has("tween"): door.tween.kill()
		var tween := create_tween()
		door.tween = tween
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(pivot, "rotation:y", goal, 0.72)

func _add_field(parent: Node3D, node_name: String, field: Dictionary, bounds: AABB, step: float,
		color: Color, collision: bool, origin := Vector3.ZERO) -> MeshInstance3D:
	var recipe := field.duplicate()
	recipe["color"] = field.get("color", color)
	var material: Material
	if FINISHES.has(node_name):
		recipe["palette"] = "solid"
		var params := {"kind": FINISHES[node_name]}
		if node_name == "SDFDoorLeaf":
			params["leaf_size"] = Vector2(field.size.x, field.size.y)
		elif node_name == "SDFTiledRoof":
			# A complete moon window fits the main attic, not the low porch or gate.
			params["attic_window"] = field.rise >= 1.8
		material = Surfaces.npr(Facade, params)
	else:
		material = Surfaces.painted()
	var part := Recipe.new()
	part.material = material
	if node_name == "SDFDoorLeaf":
		# Bake the original outline once. The hinge and its box collider own motion.
		part.kind = Recipe.Kind.INTERACTIVE
		part.mesh = models.resolve(recipe, bounds, step)
	else:
		part.kind = Recipe.Kind.BUILDING
		part.field = recipe
		part.bounds = bounds
		part.step = step
		part.solid = collision
	var instance := models.spawn(parent, node_name, part, origin) as MeshInstance3D
	if instance and not collision:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _box(origin: Vector3, size: Vector3, rounding: float) -> Dictionary:
	return {"op": "rounded_box", "offset": origin, "size": size, "rounding": rounding, "bounds_size": size}
