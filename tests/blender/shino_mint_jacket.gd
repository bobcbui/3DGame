extends RefCounted
## Shino's raglan jacket. All measurements are in the imported rig's bind space.
## The sleeve is sewn into the armhole perimeter; the hem is a single closed loop.
const SEGMENTS := 48
const ARM_BOTTOM := 7
const ARM_TOP := 11
const BODY := 0
const SLEEVE := 1
const FACING := 2
const COLLAR := 4
const ZIP_PULL := 3

# Hem at the hip, with a little extra clearance over the seat and trouser pockets.
# Each section stores height, half width, front Z and back Z in bind space.
const BLOCK := [
	Vector4(.889,.162,-.130,.116), Vector4(.892,.165,-.133,.119),
	Vector4(.899,.165,-.134,.119), Vector4(.917,.165,-.134,.118),
	Vector4(.959,.171,-.134,.119), Vector4(1.035,.157,-.144,.100),
	Vector4(1.125,.141,-.145,.074), Vector4(1.210,.145,-.148,.082),
	Vector4(1.239,.148,-.132,.082), Vector4(1.271,.150,-.111,.081),
	Vector4(1.304,.147,-.094,.077), Vector4(1.327,.138,-.082,.069),
	Vector4(1.343,.097,-.071,.063), Vector4(1.350,.052,-.059,.061),
]
# Slim, straight sleeve with enough bend allowance at the elbow.
const ARM := [
	Vector4(.181,1.289,.054,.049), Vector4(.220,1.289,.052,.048),
	Vector4(.275,1.291,.050,.046), Vector4(.320,1.290,.048,.045),
	Vector4(.344,1.288,.046,.044), Vector4(.377,1.289,.053,.050),
	Vector4(.425,1.288,.049,.046), Vector4(.458,1.289,.046,.044),
	Vector4(.479,1.290,.038,.036), Vector4(.484,1.290,.037,.035),
	Vector4(.509,1.290,.035,.033), Vector4(.511,1.290,.034,.032), Vector4(.511,1.290,.028,.027),
]
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var triangles := PackedInt32Array()
var weights := PackedFloat32Array()
var bones := PackedInt32Array()
var reference := {}
var transfer_cache := {}

func build(body: Dictionary,material: ShaderMaterial) -> ArrayMesh:
	for i in body.roles.size():
		if String(body.roles[i]).contains("Body_00"):
			_index_skin(body.arrays[i])
	assert(not reference.is_empty(), "Shino body weights are required to bake the jacket")
	var rows: Array[PackedInt32Array] = []
	for j in BLOCK.size():
		rows.append(_body_ring(BLOCK[j],BODY,j>ARM_BOTTOM and j<ARM_TOP) if j>=3 else PackedInt32Array())
	for j in range(3,BLOCK.size()-1):
		for i in SEGMENTS:
			if j>=ARM_BOTTOM and j<ARM_TOP and ((i>=6 and i<18) or (i>=30 and i<42)):
				continue
			var next: int=(i+1)%SEGMENTS
			var a:=rows[j][i]
			var outward:=Vector3(vertices[a].x,0,vertices[a].z)
			_quad(a,rows[j][next],rows[j+1][next],rows[j+1][i],outward)
	# Turn the lower edge back inside to finish the straight hem.
	var band:=_body_ring(Vector4(.893,.158,-.126,.112),FACING)
	for j in 4:
		var ring:=_body_ring(BLOCK[j],FACING)
		_join_body(band,ring,Vector3.DOWN if j==0 else Vector3.ZERO)
		band=ring
	_stand_collar()
	for side: int in [-1,1]:
		_sleeve(rows,side)
	_zip_pull()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var seam_normals: Dictionary[Vector3,Vector3]={}
	for i in normals.size():
		seam_normals[vertices[i]]=seam_normals.get(vertices[i],Vector3.ZERO)+normals[i]
	for i in normals.size():
		normals[i]=seam_normals[vertices[i]].normalized()
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=triangles
	var mesh:=ArrayMesh.new()
	mesh.resource_name="ShinoMintJacket"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	return mesh

func _body_point(row: Vector4,t: float) -> Vector3:
	var c:=cos(t)
	var s:=sin(t)
	var front:=maxf(0,c)
	var opening:=smoothstep(1.305,1.35,row.x)
	var side_hem:=.013*pow(absf(s),4.0)*(1.0-smoothstep(.89,.965,row.x))
	var y:=row.x+side_hem-opening*(.024*front+.010*pow(front,12))
	# Round the ends of the armhole where the side panel turns into the sleeve.
	var corner:=exp(-pow((absf(s)-.70)/.18,2))
	y+=corner*(.026*exp(-pow((row.x-1.210)/.046,2))-.014*exp(-pow((row.x-1.327)/.032,2)))
	var ease:=sin(10*t+.3)*.0025*(1.0-smoothstep(.965,1.055,row.x))*smoothstep(.94,.97,row.x)
	var x:=row.y*signf(s)*pow(absf(s),.87)
	var z:=lerpf(row.z,row.w,.5-.5*signf(c)*pow(absf(c),.84))
	return Vector3(x+ease*s,y,z-ease*c)

func _body_ring(row: Vector4,piece: int,armholes:=false) -> PackedInt32Array:
	var ring:=PackedInt32Array()
	for i in SEGMENTS:
		if armholes and ((i>6 and i<18) or (i>30 and i<42)):
			ring.append(-1)
		else:
			ring.append(_vertex(_body_point(row,TAU*i/SEGMENTS),piece))
	return ring

func _duplicate_ring(source: PackedInt32Array,piece: int) -> PackedInt32Array:
	var result:=PackedInt32Array()
	for id in source: result.append(_vertex(vertices[id],piece))
	return result

func _join_body(a: PackedInt32Array,b: PackedInt32Array,facing:=Vector3.ZERO) -> void:
	for i in a.size():
		var j:=(i+1)%a.size()
		var p:=vertices[a[i]]
		_quad(a[i],a[j],b[j],b[i],Vector3(p.x,0,p.z) if facing==Vector3.ZERO else facing)

func _sleeve(rows: Array[PackedInt32Array],side: int) -> void:
	var hole:=PackedInt32Array()
	for i in range(12,5,-1): hole.append(rows[ARM_TOP][posmod(i*side,SEGMENTS)])
	for j in range(ARM_TOP-1,ARM_BOTTOM,-1): hole.append(rows[j][posmod(6*side,SEGMENTS)])
	for i in range(6,19): hole.append(rows[ARM_BOTTOM][posmod(i*side,SEGMENTS)])
	for j in range(ARM_BOTTOM+1,ARM_TOP): hole.append(rows[j][posmod(18*side,SEGMENTS)])
	for i in range(18,12,-1): hole.append(rows[ARM_TOP][posmod(i*side,SEGMENTS)])
	var previous:=_duplicate_ring(hole,SLEEVE)
	var angles:=PackedFloat32Array()
	for id in hole:
		var p:=vertices[id]
		angles.append(atan2(-(p.z+.008)/.087,(p.y-1.270)/.059))
	for j in ARM.size():
		var section: Vector4=ARM[j]
		var piece:=FACING if j>=10 else SLEEVE
		if j==10: previous=_duplicate_ring(previous,FACING)
		var ring:=PackedInt32Array()
		var z:=lerpf(.003,-.010,smoothstep(.32,.5,section.x))
		for t in angles:
			var fold:=.0055*sin(t*3.0+section.x*54)*smoothstep(.32,.40,section.x)*(1.0-smoothstep(.473,.486,section.x))
			ring.append(_vertex(Vector3(side*section.x,section.y+(section.z+fold)*cos(t),z-(section.w+fold)*sin(t)),piece))
		for i in ring.size():
			var k:=(i+1)%ring.size()
			_quad(previous[i],previous[k],ring[k],ring[i],Vector3(0,cos(angles[i]),-sin(angles[i])))
		previous=ring

func _panel_at(height: float, angle: float) -> Vector3:
	for j in range(1,BLOCK.size()):
		var lower:=_body_point(BLOCK[j-1],angle)
		var upper:=_body_point(BLOCK[j],angle)
		if height<=upper.y:
			return lower.lerp(upper,inverse_lerp(lower.y,upper.y,height))
	return _body_point(BLOCK[-1],angle)

func _stand_collar() -> void:
	# Sew the rib knit to the neckline, then turn its upper edge inside.
	var previous:=PackedInt32Array()
	for i in range(SEGMENTS+1):
		var angle:=lerpf(.042,TAU-.042,float(i)/SEGMENTS)
		var root:=_body_point(BLOCK[-1],angle)
		var outward:=Vector3(sin(angle),0,-cos(angle))
		var height:=.033+.009*maxf(0,cos(angle))
		var ring:=PackedInt32Array()
		for section: Vector2 in [Vector2(0,0),Vector2(.002,.004),Vector2(-.001,height-.004),
				Vector2(-.002,height),Vector2(-.005,height),Vector2(-.006,.006)]:
			ring.append(_vertex(root+outward*section.x+Vector3.UP*section.y,COLLAR,root))
		if not previous.is_empty():
			for j in ring.size()-1:
				var normal:=Vector3.UP if j==3 else (-outward if j==4 else outward)
				_quad(previous[j],ring[j],ring[j+1],previous[j+1],normal)
		previous=ring

func _zip_pull() -> void:
	# Clip the corners of the stamped metal tab and turn both edges into a
	# shallow bevel. A real opening catches the rim light as the wearer turns.
	var outline := [Vector2(-.0035,.011),Vector2(.0035,.011),Vector2(.0057,.008),
			Vector2(.0057,-.008),Vector2(.0037,-.011),Vector2(-.0037,-.011),
			Vector2(-.0057,-.008),Vector2(-.0057,.008)]
	var rings: Array[PackedInt32Array] = []
	for section: Vector3 in [Vector3(1.0,1.0,.006),Vector3(.92,.96,.008),
			Vector3(.48,.41,.008),Vector3(.43,.38,.006)]:
		var ring:=PackedInt32Array()
		for edge: Vector2 in outline:
			var y:=1.306+edge.y*section.y
			var p:=Vector3(.0008+edge.x*section.x,y,_panel_at(y,0).z-section.z)
			ring.append(_vertex(p,ZIP_PULL))
		rings.append(ring)
	for j in rings.size()-1:
		for i in outline.size():
			var k:=(i+1)%outline.size()
			_quad(rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i],Vector3.FORWARD)
	var slider:=PackedInt32Array()
	for edge: Vector2 in [Vector2(-.0048,0),Vector2(.0048,0),Vector2(.0032,.010),Vector2(-.0032,.010)]:
		var y:=1.316+edge.y
		slider.append(_vertex(Vector3(edge.x,y,_panel_at(y,0).z-.0065),ZIP_PULL))
	_quad(slider[0],slider[1],slider[2],slider[3],Vector3.FORWARD)

func _vertex(p: Vector3,piece: int,skin_point:=Vector3.INF) -> int:
	var id:=vertices.size()
	vertices.append(p)
	normals.append(Vector3.ZERO)
	uv.append(Vector2(p.x,p.y))
	uv2.append(Vector2(p.z,piece))
	var sample:=skin_point if skin_point.is_finite() else p
	# The hem falls from the hip and picks up a little motion from the upper thigh.
	sample.y=lerpf(sample.y,.933,.48) if sample.y<.933 else sample.y
	var key:=sample.snapped(Vector3.ONE*.001)
	if not transfer_cache.has(key):
		transfer_cache[key]=_skin_at(sample)
	var skin: Array=transfer_cache[key]
	bones.append_array(skin[0])
	weights.append_array(skin[1])
	return id

func _quad(a: int,b: int,c: int,d: int,outward: Vector3) -> void:
	_face(a,b,c,outward)
	_face(a,c,d,outward)

func _face(a: int,b: int,c: int,outward: Vector3) -> void:
	var n:=(vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	if n.dot(outward)<0:
		triangles.append_array(PackedInt32Array([a,c,b]))
		n=-n
	else:
		triangles.append_array(PackedInt32Array([a,b,c]))
	normals[a]+=n
	normals[b]+=n
	normals[c]+=n

# Include the upper thighs so the long hem follows a forward stride over the trousers.
func _index_skin(arrays: Array) -> void:
	var pts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var vals: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var stride:=ids.size()/pts.size()
	for i in pts.size():
		var p:=pts[i]
		if p.y<.84 or p.y>1.385 or absf(p.x)>.54: continue
		var key:=p.snapped(Vector3.ONE*.001)
		if not reference.has(key): reference[key]=[p,ids.slice(i*stride,(i+1)*stride),vals.slice(i*stride,(i+1)*stride)]

func _skin_at(p: Vector3) -> Array:
	var neighbors: Array=[]
	var distances: Array[float]=[]
	for sample: Array in reference.values():
		var d:=p.distance_squared_to(sample[0])
		var k:=distances.bsearch(d)
		if k>=6: continue
		neighbors.insert(k,sample)
		distances.insert(k,d)
		if neighbors.size()>6:
			neighbors.pop_back()
			distances.pop_back()
	var sums: Dictionary={}
	for i in neighbors.size():
		var s: Array=neighbors[i]
		for j in s[1].size():
			var id: int=s[1][j]
			sums[id]=float(sums.get(id,0.0))+float(s[2][j])/(distances[i]+.00006)
	var order:=sums.keys()
	order.sort_custom(func(a:int,b:int):return sums[a]>sums[b])
	var ids:=PackedInt32Array([0,0,0,0])
	var vals:=PackedFloat32Array([0,0,0,0])
	var total:=0.0
	for i in mini(4,order.size()):
		ids[i]=order[i]
		vals[i]=sums[ids[i]]
		total+=vals[i]
	for i in 4: vals[i]/=total
	return [ids,vals]
