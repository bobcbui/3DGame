extends RefCounted
## Transient meshes in world space. One material and one draw per ribbon or particle fan.
const Sigil:=preload("res://games/princess/estate_sigil.gd")
const Chain:=preload("res://games/princess/estate_chain_arc.gd")
const Frost:=preload("res://games/princess/estate_frost.gd")
const BladeImpact:=preload("res://games/princess/estate_blade_impact.gd")
const BladeTrail:=preload("res://games/princess/estate_blade_trail.gd")
const Skyfall := preload("res://games/princess/estate_skyfall.gd")
const StarRise := preload("res://games/princess/estate_star_rise.gd")
const Pose := preload("res://scripts/character_combat_motion.gd")
const FAREWELL := preload("res://games/princess/assets/estate_farewell.gdshader")
const FIRE := Color("ff8839")
const ICE := Color("8ceaff")
const SUN := Color("ffca62")
const MINT := Color("64ffbf")
const LILAC := Color("cb9bff")
const WHITE := Color("fff9e2")

static func _mesh(game, tool: SurfaceTool, at: Vector3, life: float, grow: float, end: Vector3=Vector3.INF, delay:=0., hold:=.32) -> MeshInstance3D:
	var view: MeshInstance3D = game._effect(tool.commit(),Color.WHITE,at)
	view.name="SpellLight"
	var paint := view.material_override as StandardMaterial3D
	paint.vertex_color_use_as_albedo=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.emission_enabled=true
	paint.emission=Color(.09,.08,.05)
	var tween := view.create_tween()
	if delay>0:
		view.hide()
		tween.tween_interval(delay)
		tween.tween_callback(view.show)
	tween.set_parallel()
	if end.is_finite(): tween.chain().tween_property(view,"global_position",end,life)
	else: tween.chain().tween_interval(life)
	tween.tween_property(view,"scale",Vector3.ONE*grow,life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint,"albedo_color:a",0.,life*(1.-hold)).set_delay(life*hold)
	tween.chain().tween_callback(view.queue_free)
	return view

static func _tool() -> SurfaceTool:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

static func _tri(t:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,base:Color,tip:Color) -> void:
	t.set_color(base)
	t.add_vertex(a)
	t.add_vertex(b)
	t.set_color(tip)
	t.add_vertex(c)

static func _shard(t:SurfaceTool,p:Vector3,d:Vector3,width:float,col:Color) -> void:
	var axis:=d.normalized()
	var u:=axis.cross(Vector3.UP if absf(axis.y)<.95 else Vector3.RIGHT).normalized()*width
	var v:=axis.cross(u)
	var corners:=[u,v,-u,-v]
	for i in 4:
		var a:Vector3=p+corners[i]
		var b:Vector3=p+corners[(i+1)%4]
		_tri(t,a,b,p+d,col,WHITE)
		_tri(t,a,b,p-d*.4,col,Color(col,.12))

static func petals(game,at:Vector3,col:Color,radius:float,lift:=false,delay:=0.) -> void:
	var t:=_tool()
	for i in 16:
		var a:=i*2.4
		var dir:=Vector3(sin(a),.3+float(i%5)*.25,cos(a)).normalized()
		var start:=dir*radius*(.12+.034*(i%4))
		var drift:=Vector3.UP.lerp(dir,.42) if lift else dir
		_shard(t,start,drift*radius*(.053+.027*sin(a)),radius*.016,col)
	var life:=1.26 if lift else .82
	var petals_view:=_mesh(game,t,at,life,2.35,at+Vector3.UP*(1.32 if lift else .22),delay)
	petals_view.create_tween().tween_property(petals_view,"rotation:y",.92 if lift else .42,life).set_delay(delay)

# Two curling stems carry small five-petal blossoms up around the recipient.
# Use world metres so different avatar heights and scales do not squeeze the halo.
static func bloom(game,recipient:Node3D) -> void:
	var t:=_tool()
	for side in [-1.,1.]:
		var edge:=Vector3.ZERO
		var inside:=Vector3.ZERO
		for i in 29:
			var u:=float(i)/28.
			var leaf:=Vector3.RIGHT.rotated(Vector3.UP,u*4.4)*float(side)
			var p:=leaf*(.46+.14*sin(PI*u))+Vector3.UP*(.09+u*.95)
			var q:=p+Vector3.UP*.046*sin(u*PI)
			if i>0:
				_tri(t,edge,inside,p,Color(MINT,.7),WHITE)
				_tri(t,inside,p,q,WHITE,Color(MINT,.28))
			edge=p
			inside=q
			if i%3==0: _shard(t,p+leaf*.07,Vector3.UP*.046,.017,WHITE)
			if i not in [6,17,28]: continue
			var axis:=(leaf+Vector3.UP*.52).normalized()
			for n in 5:
				var d:=axis.cross(Vector3.UP).normalized().rotated(axis,TAU*n/5.+u)
				var middle:=p+d*.063+axis*.018
				var width:=axis.cross(d)*.036
				_tri(t,middle-width,middle+width,p,WHITE,SUN)
				_tri(t,middle-width,middle+width,p+d*.112+axis*.048,WHITE,Color("ffcce0"))
	var view:=_mesh(game,t,recipient.global_position,1.32,1.13,Vector3.INF,0.,.51)
	view.name="FlowerTide"
	var target:=weakref(recipient) as WeakRef
	view.create_tween().tween_method(func(u:float):
		var actor:=target.get_ref() as Node3D
		if actor: view.global_position=actor.global_position+Vector3.UP*(.72*u)
		view.rotation.y=u*2.4
	,0.,1.,1.3)

# A short asymmetric fan on contact, oriented in 3-D around the incoming path.
static func impact(game,at:Vector3,dir:Vector3,tint:Color,strength:float) -> void:
	var axis:=dir.normalized() if dir.length_squared()>.01 else Vector3.FORWARD
	var tangent:=axis.cross(Vector3.UP if absf(axis.y)<.94 else Vector3.RIGHT).normalized()
	var t:=_tool()
	for i in 11:
		var ray:=tangent.rotated(axis,i*2.4)
		var p:Vector3=ray*.044
		var v:Vector3=(ray-axis*(.25+.35*sin(i*1.8)))*(.14+.08*cos(i*4.))
		_shard(t,p+v*.45,v,.021,tint)
	var bloom:=_mesh(game,t,at,.29,2.55*strength,at-axis*.16+Vector3.UP*.09)
	bloom.scale=Vector3.ONE*.26

static func blade_impact(game,model:Node3D,head:Vector3,direction:Vector3,color:Color,move:String,killed:bool) -> void:
	BladeImpact.play(game,model,head,direction,color,move,killed)

# Only the visual is retained. The host removes the actor from targeting,
# collision, AI and rewards on the same frame as the final hit.
static func dissolve(model:Node3D,at:Vector3,height:float,tint:Color) -> void:
	var ink:=ShaderMaterial.new()
	ink.shader=FAREWELL
	ink.set_shader_parameter("origin",at)
	ink.set_shader_parameter("height",height)
	ink.set_shader_parameter("body",tint.darkened(.33))
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		# Retire per-instance surfaces (including the golem's shared fist
		# glow) while the meshes still exist, before the farewell pass.
		for i in part.get_surface_override_material_count():
			if part.get_surface_override_material(i): part.set_surface_override_material(i,null)
		part.material_override=ink
		part.material_overlay=null
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model is MeshInstance3D:
		model.material_override=ink
		model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade:=model.create_tween()
	fade.tween_method(func(p:float): ink.set_shader_parameter("progress",p),0.,1.,.44)
	fade.tween_callback(model.queue_free)

static func slipstream(game,heading:Vector3,origin:Vector3) -> void:
	var t:=_tool()
	var side:=heading.cross(Vector3.UP)
	var start:=origin+Vector3.UP*.24
	for i in 10:
		var a:=i*2.4
		var p:=side*(.44*sin(a))+Vector3.UP*(.58+.52*cos(a))
		var width:Vector3=(side*cos(a)-Vector3.UP*sin(a))*.028
		var tip:=p+heading*(1.1+.48*sin(3.*a))
		_tri(t,p+width,p-width,tip,Color(MINT,.08),WHITE)
		_shard(t,tip,heading*.13,.019,MINT)
	_mesh(game,t,start,.34,1.3,start+heading*2.8)

static func release_time(arrow:bool) -> float:
	return Pose.DURATIONS["bow_release" if arrow else "cast"]*Pose.CONTACT

static func flight_time(distance:float) -> float:
	return clampf(distance/64.,.15,.58)

static func pierce_time(distance:float) -> float:
	return maxf(.025,distance/64.)

# One gathering swirl per cast, shared by every ray of a fan or twin shot.
# A weapon swap can remove the attachment during windup. In that case use
# the last sampled world-space point instead of jumping to the new hand.
static func gather(game,fallback:Vector3,col:Color,arrow:bool,weapon:Node3D) -> MeshInstance3D:
	var t:=_tool()
	for n in 6:
		var spin:=Basis(Vector3.UP,TAU*n/6.)
		var tilt:=Basis(Vector3.RIGHT,.5 if n%2 else -.5)
		for k in 6:
			var p:=Vector3(.32-.044*k,.03*k-.09,0.).rotated(Vector3.UP,k*.21)
			var q:=Vector3(.276-.044*k,.03*k-.06,0.).rotated(Vector3.UP,(k+1)*.21)
			var edge:=Vector3.UP*(.012+.005*k)
			var tone:=Color(col,.12+.14*k)
			_tri(t,spin*tilt*p,spin*tilt*q,spin*tilt*(p+edge),tone,WHITE)
			_tri(t,spin*tilt*q,spin*tilt*(q+edge),spin*tilt*(p+edge),tone,WHITE)
		var fleck:=spin*tilt*Vector3(.35,.06,0.)
		_shard(t,fleck,Vector3.UP*.07,.029,col)
		var ray:=spin*Vector3(.12,.035 if n%2 else -.035,0.)
		_shard(t,ray,-ray*.85,.025,col)
	var windup:=release_time(arrow)
	var pulse:=_mesh(game,t,fallback,windup+.15,.72,Vector3.INF,0.,.48)
	pulse.name="GatherLight"
	var local:bool=weapon==game.weapon_view
	var prop:=weapon.get_child(0) as Node3D
	var attachment:=weakref(prop) as WeakRef
	# The lamp and the central inlay are in unscaled mesh coordinates.
	var anchor:=Vector3.UP*.10 if arrow else StarRise.LAMP
	var update:=func(a:float):
		var current:=attachment.get_ref() as Node3D
		if current and current.is_visible_in_tree() and (not local or (not game.holstered and not game._camera_in_first_person)):
			pulse.global_position=current.to_global(anchor)
		pulse.rotation.y=a
	update.call(0.)
	pulse.visible=not local or not game._camera_in_first_person
	pulse.create_tween().tween_method(update,0.,1.65,windup)
	return pulse

const Projectile := preload("res://games/princess/estate_projectile.gd")

static func bolt(game,pulse:MeshInstance3D,end:Vector3,col:Color,arrow:bool,heavy:=false,focus:Node3D=null,offset:=Vector3.ZERO) -> void:
	var path:=Projectile.new(end,focus)
	var queue:=pulse.create_tween()
	if focus: queue.tween_method(path.sample,0.,1.,release_time(arrow))
	else: queue.tween_interval(release_time(arrow))
	queue.tween_callback(func():
		_flying_bolt(game,pulse.global_position+offset,path,col,arrow,heavy)
	)

static func pierce(game,pulse:MeshInstance3D,origin:Vector3,end:Vector3,col:Color) -> void:
	var path:=Projectile.new(end,null)
	path.pierce_origin=origin
	var queue:=pulse.create_tween()
	queue.tween_interval(release_time(true))
	queue.tween_callback(func():
		_flying_bolt(game,pulse.global_position,path,col,true,true)
	)

# A single swept pair of vanes fans out behind the point of the arrow.
static func _vanes(t:SurfaceTool,col:Color,scale:float) -> void:
	for side in [-1.,1.]:
		for layer in 3:
			var last:=Vector3.ZERO
			var inner:=last
			for i in 13:
				var u:=float(i)/12.
				var edge:=Vector3(side*u*(1.19-.20*layer),.21*sin(u*4.)-.10*layer*u,
					u*(.32+.27*layer)+.76*u*u)
				var base:=edge+Vector3(-side,.54,1.8)*(.113-.021*layer)*sin(PI*u)
				if i>0:
					var ink:=Color(col if layer!=1 else MINT,.91-.24*layer)
					_tri(t,last*scale,edge*scale,inner*scale,WHITE,ink)
					_tri(t,inner*scale,base*scale,edge*scale,ink,WHITE)
				last=edge
				inner=base

static func _flying_bolt(game,start:Vector3,path:Projectile,col:Color,arrow:bool,heavy:bool) -> void:
	var length:=start.distance_to(path.point)
	if length<.05: return
	var piercing:=path.pierce_origin.is_finite()
	var t:=_tool()
	# Both meshes use local -Z. The flight path supplies their world-space axes.
	var dir:=Vector3.FORWARD
	var side:=Vector3.RIGHT
	var up:=Vector3.UP
	var scale:=minf(1.55 if heavy else 1.,length*.72)
	var shaft:=dir*scale
	if arrow:
		# The nocked arrow becomes a light arrow at release. Its tail starts
		# at the string. Longer trails belong to the wake ahead of the bow.
		_shard(t,shaft*.10,shaft*.16,.051*scale,col)
		_shard(t,-shaft*.125,shaft*.25,.014*scale,WHITE)
		if piercing: _vanes(t,col,minf(1.,length*.45))
		for i in 3:
			var vane:=Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*i/3.)*.048*scale
			_tri(t,-shaft*.09,-shaft*.215,-shaft*.245+vane,WHITE,col)
	else:
		_shard(t,Vector3.ZERO,shaft*.38,.173*scale,col)
		for i in 5:
			var orbit:=side.rotated(dir,TAU*i/5.)*.21*scale
			_shard(t,orbit-shaft*.22,shaft*.17,.043*scale,WHITE)
		for cross:Vector3 in [side,up]:
			var width:=cross*.10*scale
			_tri(t,width,-width,-dir*minf(3.8,length*.7),col,Color(col,0.))
	var life:=pierce_time(length) if piercing else flight_time(length)
	var view:=_mesh(game,t,start,life,1.,Vector3.INF,0.,.84)
	view.name="FlyingLight"
	# A short comet wake lingers after the bright core passes.
	var trail:MeshInstance3D
	var lag:=minf(.022,life*.12) if length>1.2 else 0.
	if length>1.2:
		var wake:=_tool()
		if arrow:
			for cross:Vector3 in [side,up]:
				var edge:=cross*.032*scale
				_tri(wake,edge,-edge,-dir*.84,Color(col,.68),Color(col,0.))
		for i in 9:
			var a:=i*2.4
			var tail:=side.rotated(dir,a)*(.09 if arrow else .17)*(1.+i*.07)
			_shard(wake,tail-dir*(i*.09),dir*(.12 if arrow else .19),.021 if arrow else .036,col)
		trail=_mesh(game,wake,start,life+.26,.36,Vector3.INF,lag+.85*life/length)
		trail.name="ProjectileWake"
	path.launch(view,trail,life,lag,arrow,col)

static func crescent(game,start:Vector3,end:Vector3,col:Color) -> void:
	var t:=_tool()
	var dir:=start.direction_to(end).slide(Vector3.UP).normalized()
	var side:=dir.cross(Vector3.UP)
	for i in 32:
		var a:=(i-16)*.075
		var b:=a+.075
		var p:=side*sin(a)*1.7+dir*(cos(a)-1.)*1.7
		var q:=side*sin(b)*1.7+dir*(cos(b)-1.)*1.7
		var inset:=dir*(.29*cos(a*1.28))
		_tri(t,p,q,p-inset,WHITE,col)
		_tri(t,p-inset,q-inset,q,col,WHITE)
	_mesh(game,t,start,.61,1.15,end)

static func frost(game,at:Vector3,radius:float,delay:=0.,surface:Sigil.Ground.Patch=null) -> void:
	Frost.cast(game,at,radius,delay,surface)

static func blade(game,actor:MorphAvatar,weapon:Node3D,move:String,forward:Vector3,reach:float,full:bool,angle:float,col:Color) -> void:
	var final:=move=="finishing_slash"
	var tint:=SUN if final else (Color("ffcf9a") if move=="rising_slash" else col)
	BladeTrail.begin(game,actor,weapon,move,tint)
	if not full and not final: return
	# Only a cleave or radial skill sends a wave beyond the actual blade.
	# The last beat has a fixed forward opening, not a revolving full ring.
	var contact:float=Pose.DURATIONS[move]*Pose.CONTACT
	var width:=TAU if full else angle*2.
	var side:=forward.cross(Vector3.UP)
	var origin:=actor.global_position+Vector3.UP*(.58 if full else .78)
	var t:=_tool()
	for layer in 2:
		var count:=76 if full else 34
		var before:=Vector3.ZERO
		var inside:=Vector3.ZERO
		for i in count+1:
			var u:=float(i)/count
			var a:=width*(u-.5)
			var d:=forward*cos(a)+side*sin(a)
			var taper:=sin(PI*u)
			var lift:=.18*sin(a*2.) if full else .32*absf(sin(a))
			var rim:=d*(reach-.33*layer)+Vector3.UP*(lift if layer==0 else .14-lift)
			var inner:=rim-d*(.28 if layer==0 else .10)*taper
			if i>0:
				var edge:=Color(WHITE,(.27+.69*taper) if layer==0 else .71*taper)
				var glow:=Color(tint,.03)
				_tri(t,before,rim,inside,edge,glow)
				_tri(t,inside,inner,rim,glow,edge)
				if i%4==0 and layer==0:
					_shard(t,rim-d*.16,d*.14+Vector3.UP*.11,.034,tint)
			before=rim
			inside=inner
	var life:=.47 if full else .36
	var wave:=_mesh(game,t,origin,life,1.,Vector3.INF,contact-.046,.26)
	wave.name="CleaveWave"
	wave.scale=Vector3.ONE*.56
	if full:
		wave.create_tween().tween_property(wave,"rotation:y",-.9,life).set_delay(contact-.046).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
