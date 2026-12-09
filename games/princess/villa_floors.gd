extends RefCounted
## Metres in the castle's local coordinates. Blender reads the same plan for its surfaces.
const PLAN := preload("res://games/princess/assets/villa_layout.json")
const SETTEES := [Vector2(-10.8,-2.4),Vector2(10.8,-2.4)]
const WRITING_DESK := Vector2(-9.1,-1.2)
const READING_TABLES := [Vector2(-11.1,-12.1),Vector2(-11.1,-16.2),Vector2(11.1,-12.1),Vector2(11.1,-16.2)]
static var level_y: float = PLAN.data.upper_y
static var ceiling_y: float = PLAN.data.ceiling_y
static var hall := Rect2(-PLAN.data.width * .5, -PLAN.data.depth * .5, PLAN.data.width, PLAN.data.depth)
static var rear_hall := Rect2(-PLAN.data.keep_width*.5,PLAN.data.keep_back,PLAN.data.keep_width,hall.position.y-PLAN.data.keep_back)
static var passage_half: float = PLAN.data.keep_passage*.5
static var tower_radius: float = PLAN.data.front_tower_radius
static var stair := Rect2(PLAN.data.stair_x - PLAN.data.stair_width * .5, PLAN.data.stair_back, PLAN.data.stair_width, PLAN.data.stair_front - PLAN.data.stair_back)
static var balcony := Rect2(-PLAN.data.balcony_width * .5, hall.end.y, PLAN.data.balcony_width, PLAN.data.balcony_front - hall.end.y)

static func upstairs(point: Vector2, height: float) -> bool:
	return height >= level_y - .23 and height < ceiling_y + .08 and (hall.has_point(point) or balcony.has_point(point) or rear_hall.has_point(point))

static func tower_site(side: float) -> Vector2:
	return Vector2(side*float(PLAN.data.front_tower_x),PLAN.data.front_tower_z)

static func stair_height(z: float) -> float:
	return clampf((stair.end.y-z)/stair.size.y, 0.0, 1.0) * level_y

static func room_name(point: Vector2, height: float) -> String:
	if upstairs(point, height):
		if rear_hall.has_point(point): return "城堡长廊"
		return "观湖阳台" if balcony.has_point(point) else "二楼起居厅"
	if stair.has_point(point) and height > .20 and height - stair_height(point.y) < 1.25: return "橡木楼梯"
	return ""

static func placement_error(point: Vector2, radius: float, upper: bool) -> String:
	if stair.grow(radius + .22).has_point(point): return "请给楼梯和扶手留出空间"
	if absf(point.y-hall.position.y)<radius+1.0 and absf(point.x)<passage_half+radius:
		return "请给城堡通道留出空间"
	if rear_hall.grow(radius+.22).has_point(point):
		if not rear_hall.grow(-radius-.32).has_point(point):
			return "请与城堡石墙留出间距"
		for table: Vector2 in READING_TABLES:
			if Rect2(table-Vector2(1.33,.44),Vector2(2.66,.88)).grow(radius+.14).has_point(point):
				return "请给阅览桌留出空间"
		return ""
	if not upper: return ""
	if not hall.grow(-radius-.22).has_point(point) and not balcony.grow(-radius-.20).has_point(point): return "请在二楼平层或阳台内摆放"
	if point.distance_to(Vector2(0, hall.end.y)) < radius + 2.4: return "请给阳台门留出空间"
	for sofa: Vector2 in SETTEES:
		if point.distance_to(sofa)<radius+1.04: return "请给起居厅沙发留出空间"
	if point.distance_to(WRITING_DESK)<radius+.78: return "请给书桌留出空间"
	return ""

static func add_keep_collisions(world, parent: Node3D) -> void:
	var rear := rear_hall
	var height := ceiling_y
	for floor_y: float in [0.0,level_y,height]:
		world.solid(parent,Vector3(0,floor_y-.13,rear.get_center().y),Vector3(rear.size.x,.26,rear.size.y))
	for floor_y: float in [0.0,level_y]:
		for at: Vector2 in READING_TABLES:
			world.solid(parent,Vector3(at.x,floor_y+.475,at.y),Vector3(2.65,.95,.86))
	for side: float in [-1.0,1.0]:
		world.solid(parent,Vector3(side*rear.size.x*.5,height*.5,rear.get_center().y),Vector3(.42,height,rear.size.y))
		if rear.size.x > hall.size.x:
			var shoulder := (rear.size.x-hall.size.x)*.5
			world.solid(parent,Vector3(side*(hall.size.x*.5+shoulder*.5),height*.5,rear.end.y),Vector3(shoulder,height,.42))
		for z: float in [-9.8,-18.9]:
			world.solid(parent,Vector3(side*8.1,height*.5,z),Vector3(.73,height,.73))
		for floor_y: float in [0.0,level_y]:
			for shelf: float in [5.0,11.5,15.5]:
				world.solid(parent,Vector3(side*shelf,floor_y+1.29,rear.position.y+.72),Vector3(2.57,2.52,.86))
	var entrance_half := float(PLAN.data.district.library_door_width)*.5
	var flank := rear.size.x*.5-entrance_half
	for side: float in [-1.0,1.0]:
		world.solid(parent,Vector3(side*(entrance_half+flank*.5),level_y*.5,rear.position.y),Vector3(flank,level_y,.45))
	world.solid(parent,Vector3(0,(height+level_y)*.5,rear.position.y),Vector3(rear.size.x,height-level_y,.45))

static func split_back_wall(world, parent: Node3D, height: float, base: float) -> void:
	var span := hall.size.x*.5-passage_half
	for side: float in [-1.0,1.0]:
		world.solid(parent,Vector3(side*(passage_half+span*.5),base+height*.5,hall.position.y),Vector3(span,height,.28))

static func add_collisions(world, parent: Node3D) -> void:
	var left := hall.position.x
	var right := hall.end.x
	var front := hall.end.y
	var back := hall.position.y
	var top := level_y
	var high := ceiling_y-top
	# Four slabs leave a full-height stairwell. Their bottom faces also stop the camera downstairs.
	for slab: Rect2 in [Rect2(left, back, stair.position.x-left, hall.size.y),
			Rect2(stair.end.x, back, right-stair.end.x, hall.size.y),
			Rect2(stair.position.x, back, stair.size.x, stair.position.y-back),
			Rect2(stair.position.x, stair.end.y, stair.size.x, front-stair.end.y), balcony]:
		world.solid(parent,Vector3(slab.get_center().x,top-.13,slab.get_center().y),Vector3(slab.size.x,.26,slab.size.y))
	var wedge := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [stair.position.x, stair.end.x]:
		points.append(Vector3(x,-.07,stair.end.y))
		points.append(Vector3(x,-.07,stair.position.y))
		points.append(Vector3(x,top,stair.position.y))
	wedge.points=points
	var ramp := StaticBody3D.new()
	ramp.name = "OakStairFlight"
	var shape := CollisionShape3D.new()
	shape.shape = wedge
	ramp.add_child(shape)
	parent.add_child(ramp)
	var rise := atan2(top,stair.size.y)
	for x: float in [stair.position.x,stair.end.x]:
		var handrail: StaticBody3D = world.solid(parent,Vector3(x,top*.5+.47,stair.get_center().y),Vector3(.12,.94,Vector2(top,stair.size.y).length()))
		handrail.rotation.x = rise
		# The gallery rail encloses the void on three sides and opens at the upper landing.
		world.solid(parent,Vector3(x,top+.48,stair.get_center().y),Vector3(.13,.96,stair.size.y))
	world.solid(parent,Vector3(stair.get_center().x,top+.48,stair.end.y),Vector3(stair.size.x,.96,.14))
	var wing_width := (hall.size.x-float(PLAN.data.door_width))*.5
	for side: float in [-1,1]:
		world.solid(parent,Vector3(side*(right-wing_width*.5),top+high*.5,front),Vector3(wing_width,high,.25))
		world.solid(parent,Vector3(side*right,top+high*.5,0),Vector3(.26,high,hall.size.y))
		world.solid(parent,Vector3(side*balcony.size.x*.5,top+.55,balcony.get_center().y),Vector3(.18,1.1,balcony.size.y))
	split_back_wall(world,parent,high,top)
	world.solid(parent,Vector3(0,ceiling_y+.10,0),Vector3(hall.size.x,.20,hall.size.y))
	world.solid(parent,Vector3(0,top+.55,balcony.end.y),Vector3(balcony.size.x,1.1,.18))
