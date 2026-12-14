extends MultiMeshInstance3D
## One cached silhouette per boss, one draw for all the impacts of a cast.
## The only source of placement and scale is the resolved warning snapshot.
const Pattern:=preload("res://games/princess/estate_fauna_move.gd")
const M:=Pattern.M
const Paint:=preload("res://games/princess/assets/estate_vault_burst.gdshader")
const SOUNDS:={M.ROOT:&"roots",M.MOON:&"moon",M.LAVA:&"magma"}
const LIFE:=1.24
static var _shapes:Dictionary={}
var _age:=0.
var _hero:Node3D

static func release(game,attack:Pattern) -> void:
	if not SOUNDS.has(attack.move) or attack.impacts.is_empty(): return
	var arena:Node3D=game.dungeons.arena
	var center:=attack.target
	center.y=arena.global_position.y+.036
	if not _shapes.has(attack.move): _shapes[attack.move]=_build(attack.move)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=_shapes[attack.move]
	batch.instance_count=attack.impacts.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,placement(attack,i,center))
	var view:=new()
	view.name="VaultImpact"
	view.multimesh=batch
	view.cast_shadow=SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin=2.
	view._hero=game.player
	var ink:=ShaderMaterial.new()
	ink.shader=Paint
	view.material_override=ink
	arena.add_child(view)
	view.global_position=center
	view._process(0.)
	game.combat_audio.landing(view,SOUNDS[attack.move],game.player,0.)

static func placement(attack:Pattern,i:int,center:Vector3) -> Transform3D:
	var area:=attack.impacts[i]
	var offset:=Vector3(area.x-center.x,0.,area.y-center.z)
	var scale3:=Vector3(area.z,minf(1.35,area.z*.61),area.z)
	var axes:=Basis(Vector3.UP,i*2.4+(.73 if attack.surge else .0))
	return Transform3D(axes.scaled(scale3),offset)

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE or not is_instance_valid(_hero):
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)
	material_override.set_shader_parameter("hero",_hero.global_position+Vector3.UP*1.07)

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color) -> void:
	st.set_color(ink)
	for p:Vector3 in [a,b,c,a,c,d]: st.add_vertex(p)

static func _dir(a:float) -> Vector3:
	return Vector3(cos(a),0.,sin(a))

static func _build(move:int) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow:=Color("e1ff8b") if move==M.ROOT else (Color("a7eeff") if move==M.MOON else Color("ffb653"))
	# UV.x selects the animation, UV.y offsets each stem or spark in time.
	st.set_uv(Vector2.ZERO)
	for i in 48:
		var a:=_dir(TAU*i/48.)
		var b:=_dir(TAU*(i+1)/48.)
		_quad(st,a*.94,a,b,b*.94,glow)
		_quad(st,a*.52,a*.94,b*.94,b*.52,Color(glow,.18))
	for i in (3 if move==M.MOON else 5):
		if move==M.MOON: _crescent(st,i)
		else: _spire(st,i,move==M.ROOT)
	for i in 16:
		var seed:=fposmod(i*.618,1.)
		st.set_uv(Vector2(3.,seed))
		var n:=_dir(i*2.4)
		var t:=n.cross(Vector3.UP)
		var p:=n*(.3+.23*seed)
		var u:=Vector3.UP*(.053+.055*seed)+n*.026
		var v:=(t+n*.43)*.023
		_quad(st,p-u,p-v,p+u,p+v,glow if i%2 else Color.WHITE)
	return st.commit()

# Hooked roots have a dark outer bark and a gold-green inner vein.
# The caldera breaks into shorter basalt wedges with a molten split.
static func _spire(st:SurfaceTool,i:int,root:bool) -> void:
	var n:=_dir(TAU*i/5.)
	var t:=n.cross(Vector3.UP)
	var high:=.89+.23*cos(i*4.1)
	if not root: high*=.75+.37*sin(i*7.81)
	var shade:=["434c30","817236","caff7c","65c85e","346743"] if root else ["522131","ee4220","fff48d","ff912f","862c20"]
	if not root:
		# Broken seams outlast the first flash and connect the rising wedges.
		st.set_uv(Vector2(4.,0.))
		var line:=n*.08
		for step in 5:
			var to:=n*(.17*(step+1))+t*(.097*sin(step*5.1+i))
			var w:=t*(.087-.013*step)
			_quad(st,line-w,to-w,to+w,line+w,Color("cb301ccc"))
			_quad(st,line-w*.3,to-w*.3,to+w*.3,line+w*.3,Color("ffe37b"))
			line=to
	var prev:=PackedVector3Array()
	st.set_uv(Vector2(1.,fposmod(i*.38,1.)))
	for j in 6:
		var f:=j/5.
		var r:=.49+.29*sin(f*2.76)-.11*f if root else .34+.34*f
		var p:=n*r+t*(.22*f*f)+Vector3.UP*(high*f-.05)
		var width:=(.092 if root else .16)*(1.-f*f)
		var next:=PackedVector3Array()
		for k in 5:
			var a:=TAU*k/5.+.4*f
			next.append(p+width*(n*cos(a)+t*sin(a)))
		if j>0:
			for k in 5:
				var ink:=Color(shade[k])
				if not root and j>=3+posmod(k+i,3):
					ink=ink.lerp(Color("2a2235"),.78 if k!=2 else .43)
				_quad(st,prev[k-1],prev[k],next[k],next[k-1],ink)
		if root and j in [2,4]:
			var tip:=p+t*(.21 if j==4 else -.23)+Vector3.UP*.27
			var mid:=(p+tip)*.5+n*.072
			_quad(st,p,mid+Vector3.UP*.09,tip,mid,Color("d7fa79"))
			_quad(st,p,mid,tip,mid-Vector3.UP*.08,Color("52bd61"))
		prev=next

static func _crescent(st:SurfaceTool,i:int) -> void:
	st.set_uv(Vector2(2.,i/3.))
	var outer:=Vector3.ZERO
	var edge:=Vector3.ZERO
	var inner:=Vector3.ZERO
	for j in 25:
		var f:=j/24.
		var n:=_dir(TAU*i/3.+f*1.93)
		var p:=n*.87+Vector3.UP*(.05+.94*f*f)
		var wide:=(Vector3.UP*.23-n*.16)*sin(f*PI)
		if j>0:
			_quad(st,outer,p,p+wide*.2,edge,Color("e9fdff"))
			_quad(st,edge,p+wide*.2,p+wide,inner,Color("b4a1ffde"))
			_quad(st,inner,p+wide,p+wide*1.52,inner+(inner-outer)*.52,Color("748bff69"))
		outer=p
		edge=p+wide*.2
		inner=p+wide
