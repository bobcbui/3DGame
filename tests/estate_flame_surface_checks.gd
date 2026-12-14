extends "res://tests/estate_incline_checks.gd"
## Sample between the vertices. A radial mesh can have every vertex on
## the floor and still bridge the ridge by many centimetres.
const Fire:=preload("res://games/princess/estate_spell_fire.gd")
var probes:=0

func ground(p:Vector2) -> Vector3:
	probes+=1
	return super.ground(p)

func inspect_cast(center:Vector3,radius:float) -> void:
	probes=0
	var surface:=Seal.cast(self,center,radius,Color.ORANGE,.12)
	Fire.field(self,center,radius,radius>4.,.12,surface)
	var samples:=probes
	assert(samples==surface.points.size())
	var pool:=outside.get_node("FireBloom") as Fire
	var data:=pool.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var part:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var error:=0.
	var count:=0
	for i in range(0,index.size(),3):
		if part[index[i]].y<1.5: continue
		var p:=(vertices[index[i]]+vertices[index[i+1]]+vertices[index[i+2]])/3.
		if Vector2(p.x,p.z).length()>radius: continue
		p+=pool.global_position
		error=maxf(error,absf(p.y-super.ground(Vector2(p.x,p.z)).y-.12))
		count+=1
	assert(count>0 and error<.001)
	# Probe both sides of the diagonal and the tilted landing frames.
	for i in 64:
		var station:=Vector2.from_angle(i*2.39996)*radius*.87*sqrt(float(i)/64.)
		var frame:=surface.tangent_frame(station,i*.31)
		var pos:=frame.origin+center
		var expected:=super.ground(Vector2(pos.x,pos.z))
		assert(absf(pos.y-expected.y-.12)<.001)
		if absf(pos.z+8.)>.46:
			var ripple:=center+frame*Vector3(.28,0.,.14)
			assert(absf(ripple.y-super.ground(Vector2(ripple.x,ripple.z)).y-.12)<.001)
	# Each primary and secondary plume must meet the floor independently.
	var roots:=0
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	for i in range(surface.points.size(),vertices.size()):
		if part[i].y>.5 or uv[i].x!=0.: continue
		if part[i-1]==part[i] and uv[i-1].x==0.: continue
		var base:=Vector3.ZERO
		for k in Fire.SIDES: base+=vertices[i+k]
		base=base/Fire.SIDES+center
		assert(absf(base.y-super.ground(Vector2(base.x,base.z)).y-.12)<.001)
		roots+=1
	assert(roots==2*clampi(roundi(radius*9.),24,42))
	print("FIRE_PATCH radius %.1f, %d samples, %d faces, max error %.5f m"%[radius,samples,count,error])
	pool.free()
	outside.get_node("GroundSigil").free()

func _run() -> void:
	estate=self
	dungeons=self
	outside=Node3D.new()
	root.add_child(outside)
	root.add_child(player)
	root.add_child(camera)
	grade=.45
	crest=true
	var hill:=slope()
	await physics_frame
	await physics_frame
	var center:=ground(Vector2(.37,-7.32))+Vector3.UP*.12
	for r in [2.7,3.5,5.]: inspect_cast(center,r)
	hill.free()
	print("ESTATE_FLAME_SURFACE_OK")
	quit()
