extends MeshInstance3D
## Preview and hit testing share the horizontal footprint in world metres.
const Disc:=preload("res://games/princess/assets/estate_skill_disc.gdshader")
const Ground:=preload("res://games/princess/estate_cast_ground.gd")
enum Shape { NONE, SELF, GROUND, LINE, FAN }
const PATTERNS := [
	{2:[Shape.SELF,4.],4:[Shape.SELF,5.],10:[Shape.LINE,1.5],11:[Shape.SELF,5.],12:[Shape.LINE,1.1]},
	{1:[Shape.GROUND,2.7],3:[Shape.GROUND,2.7],4:[Shape.GROUND,4.5],10:[Shape.GROUND,4.],11:[Shape.SELF,6.],12:[Shape.GROUND,5.]},
	{3:[Shape.GROUND,2.7],4:[Shape.GROUND,4.5],10:[Shape.FAN,.34],11:[Shape.LINE,.85],12:[Shape.GROUND,3.5]}
]
var slot:int
var trigger:Key
var origin:Vector3
var point:Vector3
var heading:Vector3
var pointer_heading:=false
var reach:float
var width:float
var shape:int
var cursor:Vector2
var allowed:=true
var hit_count:=0
var _marks:=MultiMeshInstance3D.new()
static var _brackets:ArrayMesh
var _surface:=ImmediateMesh.new()
var _disc:ShaderMaterial
var _anchor:=Vector3.INF
var _last_point:=Vector3.INF
var _last_origin:=Vector3.INF

func setup(game,index:int,key:Key,initial_cursor:=Vector2.INF) -> void:
	slot=index
	trigger=key
	var pattern:Array=PATTERNS[game.combat.equipped][slot]
	shape=pattern[0]
	width=pattern[1]
	reach=game.combat.skill(slot)[2]
	cursor=initial_cursor if initial_cursor.is_finite() else game.get_viewport().get_mouse_position()
	mesh=_surface
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	if shape==Shape.GROUND or shape==Shape.SELF:
		_disc=ShaderMaterial.new()
		_disc.shader=Disc
		if shape==Shape.GROUND: _disc.set_shader_parameter("marker",.26/width)
		material_override=_disc
	else:
		material_override=paint
	_marks.name="AffectedTargets"
	_marks.material_override=paint
	_marks.cast_shadow=SHADOW_CASTING_SETTING_OFF
	_marks.multimesh=MultiMesh.new()
	_marks.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	if not _brackets: _brackets=_target_arcs()
	_marks.multimesh.mesh=_brackets
	add_child(_marks)
	var region:Node=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	region.add_child(self)
	refresh(game)

# Piercing casts pass through actors, but the wall mask stops both light and preview.
static func path_end(game,start:Vector3,direction:Vector3,distance:float) -> Vector3:
	return Ground.lane_end(game,start,direction,distance)

static func _ray(game,a:Vector3,b:Vector3) -> Dictionary:
	return Ground.ray(game,a,b)

# A chest-level cursor ray often reaches the back wall above the floor.
# Pick visible opponents before that wall, then project only their XZ.
func _cursor_hit(game,start:Vector3,end:Vector3) -> Dictionary:
	if shape!=Shape.GROUND: return _ray(game,start,end)
	var q:=PhysicsRayQueryParameters3D.create(start,end,1|game.Wildling.LAYER,[game.player.get_rid()])
	var space:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(q)
	while not hit.is_empty():
		var body:=hit.collider as CollisionObject3D
		if not body or body.collision_layer&1: break
		if body in game._wildlings and body.is_visible_in_tree() and game.combat.valid_target(game,body):
			return {"position":body.global_position,"normal":Vector3.UP}
		# Ignore other actors and stale colliders without ignoring scenery.
		var excluded:=q.exclude
		excluded.append(hit.rid)
		q.exclude=excluded
		hit=space.intersect_ray(q)
	return hit

func _floor(game,at:Vector3) -> Vector3:
	return Ground.impact_point(game,at,.12)

func refresh(game) -> void:
	origin=game.player.global_position
	heading=Vector3(-sin(game.yaw),0,-cos(game.yaw))
	allowed=true
	point=origin
	if shape!=Shape.SELF:
		var pixel:Vector2=cursor*Vector2(game.viewport.size)/game.get_viewport().get_visible_rect().size
		var start:Vector3=game.camera.project_ray_origin(pixel)
		var far_end:Vector3=start+game.camera.project_ray_normal(pixel)*120.
		var hit:=_cursor_hit(game,start,far_end)
		var dest:Vector3=hit.get("position",far_end)
		var delta:=(dest-origin).slide(Vector3.UP)
		if delta.length()>.05: heading=delta.normalized()
		if shape==Shape.GROUND:
			point=_floor(game,origin+delta.limit_length(reach))
			allowed=absf(point.y-origin.y)<14. and _ray(game,origin+Vector3.UP*1.32,point+Vector3.UP*.32).is_empty()
			if not hit.is_empty() and hit.normal.y<.45 and delta.length()<=reach: allowed=false
		else:
			point=origin+heading*reach
	if _disc:
		# The cursor can move inside the cached patch without resampling the
		# terrain. Only the shader's centre changes. The targets still update.
		if not _anchor.is_finite() or maxf(absf(point.x-_anchor.x),absf(point.z-_anchor.z))>1.:
			_anchor=point
			global_position=_anchor
			mesh=Ground.surface(game,point,width,1.)
		var shift:=point-_anchor
		_disc.set_shader_parameter("cursor_offset",Vector2(shift.x,shift.z)/width)
		_disc.set_shader_parameter("accent",Color("4ce9e6") if allowed else Color("ff6c68"))
	else:
		global_position=origin
		if point.distance_squared_to(_last_point)>=.0004 or origin.distance_squared_to(_last_origin)>=.0004:
			_last_point=point
			_last_origin=origin
			_draw_zone(game)
	if visible: _track_targets(game)

# A buffered release keeps the world point chosen on key-up. Never retarget
# the spell to the mouse's new position while the previous swing finishes.
func confirm_point(game) -> bool:
	origin=game.player.global_position
	if shape==Shape.GROUND:
		var offset:=point-origin
		return absf(offset.y)<14. and offset.slide(Vector3.UP).length()<=reach+.001 and _ray(game,origin+Vector3.UP*1.32,point+Vector3.UP*.32).is_empty()
	point=origin if shape==Shape.SELF else origin+heading*reach
	return true

func covers(pos:Vector3) -> bool:
	var delta:=(pos-origin).slide(Vector3.UP)
	var along:=delta.dot(heading)
	match shape:
		Shape.LINE: return along>=0 and along<=reach and (delta-heading*along).length()<=width
		Shape.FAN: return delta.length()<=reach and along>=delta.length()*cos(width)
		_: return (pos-point).slide(Vector3.UP).length()<=width

# Keep a single batch at the feet of moving targets, even for a stationary cursor.
func _track_targets(game) -> void:
	var units:Array[Node3D]=game.combat.zone_units(game,self)
	hit_count=units.size()
	var batch:=_marks.multimesh
	if batch.instance_count<hit_count: batch.instance_count=maxi(8,hit_count)
	batch.visible_instance_count=hit_count
	for i in hit_count:
		var unit:=units[i]
		var at:=unit.global_position
		var height:float=game.combat.aim_point(unit).y-at.y
		if height<=.01: at=_floor(game,at)
		var radius:=clampf(height*.83,.60,1.5)
		var frame:=Basis.from_scale(Vector3(radius,1.,radius))
		# Shear vertically, keeping the same footprint on both sides of a slope.
		if unit is CharacterBody3D and unit.is_on_floor():
			var normal:Vector3=unit.get_floor_normal()
			frame.x.y=-radius*normal.x/maxf(.55,normal.y)
			frame.z.y=-radius*normal.z/maxf(.55,normal.y)
		batch.set_instance_transform(i,Transform3D(frame,at-global_position))

static func _target_arcs() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 3:
		for i in 12:
			var a:=TAU*side/3.+1.65*i/12.
			var b:=a+1.65/12.
			var p:=Vector3(sin(a),0,cos(a))
			var q:=Vector3(sin(b),0,cos(b))
			var low:=Vector3.UP*.22
			var high:=Vector3.UP*.32
			for v:Vector3 in [p+low,q+low,p+high,q+low,q+high,p+high]:
				t.set_color(Color("fb772e") if v.y<.25 else Color("ffe387"))
				t.add_vertex(v)
			for v:Vector3 in [p+high,q+high,p+high*1.82,q+high,q+high*1.82,p+high*1.82]:
				t.set_color(Color("ffae5877") if v.y<.4 else Color("ffdb8900"))
				t.add_vertex(v)
	return t.commit()

func _draw_zone(game) -> void:
	const EDGE:=Color("dafff7")
	_surface.clear_surfaces()
	_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps:=ceili(reach/1.5)
	var columns:=16 if shape==Shape.FAN else 6
	var limits:=PackedVector3Array()
	var starts:=PackedVector3Array()
	var source:=origin+Vector3.UP*Ground.EYE
	for i in columns+1:
		var offset:=width*(2.*i/columns-1.)
		var side:=heading.cross(Vector3.UP)*offset if shape==Shape.LINE else Vector3.ZERO
		var direction:=heading.rotated(Vector3.UP,offset) if shape==Shape.FAN else heading
		starts.append(source+side)
		limits.append(path_end(game,source+side,direction,reach))
	var previous:=PackedVector3Array()
	for row in steps+1:
		var t:=float(row)/steps
		var current:=PackedVector3Array()
		for i in columns+1:
			var p:=starts[i].lerp(limits[i],t)
			current.append(current[0] if i>0 and row==0 and shape==Shape.FAN else _floor(game,p)-origin)
			if row==0 or i==0: continue
			_surface.surface_set_color(Color(Color("4ce9e6"),.24+.14*t))
			for v:Vector3 in [previous[i-1],previous[i],current[i],current[i],current[i-1],previous[i-1]]:
				_surface.surface_add_vertex(v)
			if row==steps: _stroke(current[i-1],current[i],EDGE)
			if i==columns: _stroke(previous[i],current[i],EDGE)
			if i==1: _stroke(previous[0],current[0],EDGE)
			if row==1 and shape==Shape.LINE: _stroke(previous[i-1],previous[i],EDGE)
		previous=current
	_surface.surface_end()

func _stroke(a:Vector3,b:Vector3,col:Color) -> void:
	var w:=(b-a).cross(Vector3.UP).normalized()*.055
	_surface.surface_set_color(col)
	for v:Vector3 in [a+w,a-w,b+w,b+w,a-w,b-w]:
		_surface.surface_add_vertex(v+Vector3.UP*.012)
	# A fading vertical rim stays visible above dense grass at low camera angles.
	for v:Vector3 in [a,b,b+Vector3.UP*.42,b+Vector3.UP*.42,a+Vector3.UP*.42,a]:
		_surface.surface_set_color(Color(col,.82 if v==a or v==b else .0))
		_surface.surface_add_vertex(v)
