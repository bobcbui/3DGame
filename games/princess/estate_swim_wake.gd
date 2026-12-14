extends Node3D
## Small pool of world-space ripples. Only the local swimmer needs the
## close-up hand/foot contacts. Idle water does not allocate per frame.

const FOAM:=preload("res://games/princess/assets/estate_swim_wake.gdshader")
const CAPACITY:=9
const LIFETIME:=1.16
var plane:=PlaneMesh.new()
var rings:Array[MeshInstance3D]=[]
var elapsed:=PackedFloat32Array()
var cursor:=0
var wet:=false
var distance:=0.
var idle:=0.
var stroke:=0

func _init() -> void:
	name="SwimWake"
	top_level=true
	plane.size=Vector2.ONE*2.56

func reset() -> void:
	wet=false
	distance=0.
	idle=0.
	for ring in rings: ring.hide()

func _ring(where:Vector3, heading:float, effort:float, amplitude:float, light:float) -> void:
	if cursor==rings.size():
		var mesh:=MeshInstance3D.new()
		mesh.mesh=plane
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint:=ShaderMaterial.new()
		paint.shader=FOAM
		paint.render_priority=2
		mesh.material_override=paint
		rings.append(mesh)
		elapsed.append(0.)
		add_child(mesh)
	var ring:=rings[cursor]
	ring.global_position=where
	ring.rotation.y=heading
	ring.show()
	var material:ShaderMaterial=ring.material_override
	material.set_shader_parameter("age",0.)
	material.set_shader_parameter("seed",cursor*3.81)
	material.set_shader_parameter("effort",effort)
	material.set_shader_parameter("amplitude",amplitude)
	material.set_shader_parameter("daylight",light)
	elapsed[cursor]=0.
	cursor=(cursor+1)%CAPACITY

func step(game,delta:float,speed:float) -> void:
	for i in rings.size():
		var ring:=rings[i]
		if not ring.visible: continue
		elapsed[i]+=delta
		if elapsed[i]>=LIFETIME: ring.hide()
		else: ring.material_override.set_shader_parameter("age",elapsed[i]/LIFETIME)
	if game.swim.immersion<.065:
		wet=false
		return
	var point:Vector3=game.player.global_position
	point.y=game.swim.level+.022
	var heading:float=game.character.rotation.y
	var light:float=.12 if game.underground else 1.-game.estate.lighting.lamp_strength
	var effort:=smoothstep(.15,4.65,speed)
	var phase:=floori(game.character.motion.swim_phase/PI)
	if not wet:
		wet=true
		stroke=phase
		distance=0.
		idle=0.
		_ring(point,heading,0.,1.,light)
		if game.player.velocity.y< -2.: game.combat_audio.play(&"wade",4.)
	if game.swim.active and stroke!=phase and speed>.35:
		var hand:=Vector3(.38 if phase==1 else -.38,0.,.28).rotated(Vector3.UP,heading)
		_ring(point+hand,heading,.14,.64,light)
		game.combat_audio.play(&"wade",-3.+effort*5.)
	stroke=phase
	distance+=speed*delta
	idle+=delta
	if distance>=.66 or (idle>=1.05 and game.swim.active):
		_ring(point,heading,effort,.35+.29*effort,light)
		distance=0.
		idle=0.
