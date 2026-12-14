extends RefCounted
## Mesh pivots are exported in metres with their joint at local zero.
## Cache them once, including on LAN echoes. No per-frame scene traversal.
var head: Node3D
var tail: Node3D
var left: Node3D
var right: Node3D
var stride_a: Array[Node3D] = []
var stride_b: Array[Node3D] = []

const Catalog := preload("res://games/princess/estate_fauna.gd")
const WolfPose:=preload("res://games/princess/estate_wolf_pose.gd")
const SURFACE := preload("res://games/princess/assets/fauna/wild_surface.gdshader")
const WOLF_CRYSTAL := preload("res://games/princess/assets/fauna/wolf_crystal.gdshader")
const WOLF_COAT := preload("res://games/princess/assets/fauna/wolf_coat.gdshader")
const WOLF_MASK := preload("res://games/princess/assets/fauna/wolf_mask.glb")
enum Finish { FUR, SHELL, SCALES, PLUMAGE, BARK, HORN, EYE, CRYSTAL, HIDE, CROWN, CARAPACE }
const DETAILS := {"Eye": Finish.EYE, "Horn": Finish.HORN, "Runes": Finish.CRYSTAL}
static var _finishes := {}
static var _stag_coat:ShaderMaterial
static var _wolf_crystal:ShaderMaterial
static var _wolf_coat:ShaderMaterial
static var _wolf_eyes:ShaderMaterial
static var _wolf_mask:Mesh

static func _coat(kind: int) -> int:
	match kind:
		12,13,19,21,24,27,35,36,38,39,Catalog.ORCHID_MANTIS,Catalog.SOLAR_SCARAB: return Finish.SHELL
		Catalog.PARASOL,Catalog.POND_TURTLE: return Finish.CARAPACE
		25,26,43,45,47,Catalog.DUSK_SAIL: return Finish.SCALES
		22,29,44,Catalog.RIVER_KINGFISHER,Catalog.STAR_PEAFOWL: return Finish.PLUMAGE
		42: return Finish.BARK
		18,31,34,Catalog.CORAL_NEWT: return Finish.HIDE
		_: return Finish.FUR

static func _finish(index: int) -> ShaderMaterial:
	if not _finishes.has(index):
		var surface := ShaderMaterial.new()
		surface.shader = SURFACE
		surface.set_shader_parameter("finish", index)
		_finishes[index] = surface
	return _finishes[index]

const MANTLES := {
	4: preload("res://games/princess/assets/fauna/mantle_stag.glb"),
	5: preload("res://games/princess/assets/fauna/mantle_wolf.glb"),
	8: preload("res://games/princess/assets/fauna/mantle_serpent.glb"),
	9: preload("res://games/princess/assets/fauna/mantle_crane.glb"),
}

static func attach_mantle(model: Node3D, kind: int) -> void:
	var pivot:=model.get_node("Neck") if kind==8 else model
	var mantle: Node3D=MANTLES[kind].instantiate()
	pivot.add_child(mantle)
	if kind==4:
		_fit_stag(model)
		return
	if kind==5:
		_fit_wolf(model,mantle)
		return
	for part: MeshInstance3D in mantle.find_children("*","MeshInstance3D",true,false):
		_paint(part)

static func _fit_stag(model:Node3D) -> void:
	# Keep the stag's painted flank spots. Never recolour the shared road animal.
	if not _stag_coat:
		_stag_coat=ShaderMaterial.new()
		_stag_coat.shader=preload("res://games/cultivation/assets/beast_coat.gdshader")
		_stag_coat.set_shader_parameter("sky_fill",true)
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var original:=part.get_active_material(i)
			if original is ShaderMaterial and original.shader==_stag_coat.shader:
				part.set_surface_override_material(i,_stag_coat)
			elif original is StandardMaterial3D:
				var finish:int=DETAILS.get(original.resource_name,-1)
				if original.resource_name in ["Landmark_paint","Landmark_metal"] or (finish==Finish.HORN and part.get_parent().name=="Head"):
					finish=Finish.CROWN
				if finish>=0: part.set_surface_override_material(i,_finish(finish))

static func _fit_wolf(model:Node3D,mantle:Node3D) -> void:
	if not _wolf_crystal:
		_wolf_crystal=ShaderMaterial.new()
		_wolf_crystal.shader=WOLF_CRYSTAL
		_wolf_coat=ShaderMaterial.new()
		_wolf_coat.shader=WOLF_COAT
		_wolf_eyes=_wolf_coat.duplicate() as ShaderMaterial
		_wolf_eyes.set_shader_parameter("eyes",true)
		var mask:=WOLF_MASK.instantiate()
		_wolf_mask=mask.get_node("CrystalMask").mesh
		mask.free()
	# Keep the RoadWolf pivots, original forest wolf and shared mesh resources intact.
	var face:=model.get_node("WolfMask/Geometry") as MeshInstance3D
	face.mesh=_wolf_mask
	for i in face.mesh.get_surface_count():
		var eyes:=face.mesh.surface_get_material(i).resource_name=="Eye"
		face.set_surface_override_material(i,_wolf_eyes if eyes else _wolf_coat)
	for path in ["Geometry","Tail/Geometry","LFront/Geometry","RFront/Geometry","LHind/Geometry","RHind/Geometry"]:
		model.get_node(path).set_surface_override_material(0,_wolf_coat)
	for part:MeshInstance3D in mantle.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var crystal:=part.mesh.surface_get_material(i).resource_name=="Runes"
			part.set_surface_override_material(i,_wolf_crystal if crystal else _wolf_coat)
		if part.name=="FrostMark": part.reparent(model.get_node("WolfMask"),false)
	model.set_meta("wolf_pose",WolfPose.new(model))

static func pose_wolf(model:Node3D,delta:float,windup_left:float,speed:float) -> void:
	var pose:WolfPose=model.get_meta("wolf_pose")
	pose.step(model,delta,windup_left,speed)

func _init(model: Node3D, kind: int) -> void:
	var coat := _coat(kind)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		match part.name:
			"Head": head=part
			"Tail": tail=part
			"WingL": left=part
			"WingR": right=part
			"ForeL","HindR","ArmL": stride_a.append(part)
			"ForeR","HindL","ArmR": stride_b.append(part)
		_paint(part, coat)

static func _paint(part: MeshInstance3D, coat := -1) -> void:
	# Some imported glTF surfaces keep COLOR_0 with the albedo flag off.
	for i in part.mesh.get_surface_count():
		var material := part.mesh.surface_get_material(i) as StandardMaterial3D
		if material:
			material.vertex_color_use_as_albedo=true
			material.vertex_color_is_srgb=false
			var index: int = DETAILS.get(material.resource_name, coat)
			if index >= 0:
				part.set_surface_override_material(i, _finish(index))

func pose(phase: float, speed: float, casting: bool) -> void:
	var stride:=sin(phase)*minf(.39,speed*.094)
	for joint in stride_a: joint.rotation.x=stride
	for joint in stride_b: joint.rotation.x=-stride
	if left and right:
		left.rotation.z=sin(phase*.86)*.37+(.51 if casting else .0)
		right.rotation.z=-left.rotation.z
	if tail: tail.rotation.y=.19*sin(phase*.42)
	if head:
		head.rotation.x=.045*sin(phase*.51)-(.21 if casting else 0.0)
		head.rotation.y=.092*sin(phase*.27)


## The armoured stag's crest is a child of Head. Lower the rack first,
## carry it through contact, then lift away without moving the actor.
class StagPose:
	# Sole centre and shoulder height in the original stag mesh, in metres.
	const SOLE:=Vector3(0.,-.768,.061)
	const PIVOT:=Vector3(0.,.78,0.)
	const RECOVER:=.36
	var _head:Node3D
	var _tail:Node3D
	var _legs:Array[Node3D]=[]
	var _size:float
	var _breath:=0.
	var _cycle:=0.
	var _reach:=0.
	var _strike:=2.
	var _ground:WolfPose.Footing
	var _hooves:Array[Vector3]=[]
	var _lift:=PackedFloat32Array([0.,0.,0.,0.])
	var _last:=Vector3.INF
	var _up:=Vector3.UP

	func _init(model:Node3D,id:int) -> void:
		_head=model.get_node("Head")
		_tail=model.get_node("Tail")
		_size=model.scale.y
		_breath=fposmod(id*2.4,TAU)
		_cycle=fposmod(id*.382,1.)
		for limb in ["LeftFront","RightHind","RightFront","LeftHind"]:
			_legs.append(model.get_node(limb))
			_hooves.append(Vector3.ZERO)

	func reset() -> void:
		_strike=2.
		_reach=0.
		_ground=null
		_last=Vector3.INF

	func pose(model:Node3D,delta:float,speed:float,remaining:float,frame:Transform3D,
			normal:Vector3,viewer:Vector3,ignore:RID,grounded:bool) -> void:
		var motion:=frame.origin-_last
		var fresh:=motion.length_squared()>1.44
		if fresh: reset()
		_last=frame.origin
		# Echoes lack on-floor contacts. A vertical drop must not keep using
		# the old landing height just because the map coordinates are unchanged.
		var airborne:=not grounded and not fresh and absf(motion.y)>.001 \
			and motion.y*motion.y>motion.x*motion.x+motion.z*motion.z
		var distance_sq:=viewer.distance_squared_to(frame.origin)
		var near:=not airborne and distance_sq<WolfPose.DETAIL_RANGE*WolfPose.DETAIL_RANGE and model.is_inside_tree()
		if not near: _ground=null
		if normal.y<.74: normal=Vector3.UP
		var slope:=_ground.support if _ground else normal
		_up=slope if fresh else _up.slerp(slope,1.-exp(-delta*20.)).normalized()
		var tilt:=Basis(Quaternion(Vector3.UP,frame.basis.transposed()*_up))
		frame.basis=frame.basis*tilt
		var gap:=.34*(1.-_up.y)
		frame.origin-=_up*gap*_size
		# Follow the same normalized warning on the host and on echoes.
		# Contact is the exact first frame without a warning.
		if remaining>0.: _strike=clampf(1.-remaining,0.,1.)
		elif _strike<1.: _strike=1.
		else: _strike=minf(2.,_strike+delta/RECOVER)
		var brace:=smoothstep(0.,.56,_strike)*(1.-smoothstep(.60,1.,_strike))
		var dip:=smoothstep(.02,.76,_strike)*(1.-smoothstep(1.,1.65,_strike))
		var drive:=smoothstep(.56,1.,_strike)*(1.-smoothstep(1.,1.77,_strike))
		var lift:=smoothstep(1.36,1.66,_strike)*(1.-smoothstep(1.66,2.,_strike))
		# Shorten the last stride while braking. At a steady pace a grounded
		# hoof travels backwards by exactly the animal's forward distance.
		var pace:=speed/_size if remaining<=0. else 0.
		var reach:=clampf(pace/7.,.12,.31)*smoothstep(.02,.65,pace)
		_reach=move_toward(_reach,reach,delta*2.3)
		if _reach>0.:
			_cycle=fposmod(_cycle+delta*clampf(pace/(4.*maxf(.12,reach)),1.75,3.4),1.)
		_breath=fposmod(_breath+delta*2.05,TAU)
		var run:=_reach/.31
		var step:=cos(_cycle*TAU*2.)*run
		var pitch:=.126*brace+.058*drive-.035*lift+.022*step
		var sink:=.059*brace+.025*drive-.014*lift+.012*step
		var spine:=Basis(Vector3.RIGHT,pitch)
		var shift:=PIVOT-spine*PIVOT+Vector3(0.,-sink,.185*drive-.08*brace)
		for i in 4:
			var phase:=fposmod(_cycle+(.5 if i>=2 else 0.),1.)
			var swing:=1.-4.*phase if phase<.5 else 2.*smoothstep(.5,1.,phase)-1.
			var at:=_legs[i].position
			_hooves[i]=Vector3(at.x,0.,at.z+SOLE.z+swing*_reach)
			_lift[i]=.106*run*maxf(0.,-sin(phase*TAU))
		# The shoulder follows the smoothed incline, while each hoof
		# keeps its own tangent across crests and changes of grade.
		var inverse:=frame.basis.transposed()
		var vertical:=inverse.y
		if near:
			if not _ground: _ground=WolfPose.Footing.new(ignore)
			_ground.sample(model.get_world_3d().direct_space_state,frame,_hooves,_lift,
				_size,delta,sqrt(distance_sq),normal)
			shift+=vertical*_ground.height
		model.position=tilt*(shift-Vector3.UP*gap)*_size
		model.rotation=(tilt*spine).get_euler()
		var glance:=(1.-dip)*(1.-drive)
		_head.rotation.x=1.06*dip+.13*drive-.16*lift+(.039*sin(_breath+.34)+.054*step)*glance
		_head.rotation.y=.08*sin(_breath)*glance
		_tail.rotation.x=.23*brace+.38*drive
		_tail.rotation.y=.15*sin(_breath*2.)*glance
		for i in 4:
			var leg:=_legs[i]
			var hoof:=_hooves[i]
			hoof.y+=leg.position.y+SOLE.y+_lift[i]
			if _ground:
				hoof+=vertical*_ground.offsets[i]
				# Roll from the rounded heel to the split front rim. The two
				# lobes of the hoof sit 24 mm either side of the pivot line.
				var axis_up:=(shift+spine*leg.position-hoof+Vector3.BACK*SOLE.z).normalized()
				var lean:=inverse*_ground.normals[i]-axis_up
				hoof.y+=clampf(.05*lean.length_squared()+.019*absf(lean.x)-.008,0.,.042)
			# A single pivot carries each whole leg. Solve its length and
			# rotation from the planted hoof, including the toe's forward offset.
			var down:=spine.transposed()*(hoof-shift)-leg.position
			var length:=sqrt(maxf(.01,down.length_squared()-SOLE.z*SOLE.z))
			var scale_y:=clampf(length,.55,.93)/-SOLE.y
			if absf(down.x)<.000001:
				leg.rotation=Vector3(atan2(SOLE.z,length)-atan2(down.z,-down.y),0.,0.)
				leg.scale=Vector3(1.,scale_y,1.)
			else:
				var axis:=Vector3(0.,-length,SOLE.z)
				var swing:=Basis(Quaternion(axis.normalized(),down.normalized()))
				leg.basis=swing.scaled_local(Vector3(1.,scale_y,1.))
