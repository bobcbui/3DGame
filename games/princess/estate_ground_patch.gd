extends ArrayMesh
## A world-aligned patch shared by cast previews, impacts and enemy warnings.
## The 1 m grid subdivides the walking mesh's 4 m cells on the same diagonal.
## The shader clips the square in XZ for spells or in XYZ for a melee reach.
var size:Vector2
var points:PackedVector3Array
var triangles:PackedInt32Array
var _stride:int
var _flat:bool

# Interpolate on the same two triangles that are visible under the effect.
# Coordinates and result are local to the patch, including its floor bias.
func local_y(offset:Vector2) -> float:
	if _flat: return points[0].y
	var x:=clampf(offset.x-points[0].x,0.,_stride-1.)
	var z:=clampf(offset.y-points[0].z,0.,points.size()/_stride-1.)
	var col:=mini(floori(x),_stride-2)
	var row:=mini(floori(z),points.size()/_stride-2)
	var i:=row*_stride+col
	x-=col
	z-=row
	var east:=points[i+1].y
	var south:=points[i+_stride].y
	if x+z<=1.: return points[i].y*(1.-x-z)+east*x+south*z
	return points[i+_stride+1].y*(x+z-1.)+east*(1.-z)+south*(1.-x)

# Shear only height, keeping the horizontal footprint of each ripple.
func tangent_frame(offset:Vector2,angle:float) -> Transform3D:
	var basis:=Basis(Vector3.UP,angle)
	var height:=local_y(offset)
	if not _flat:
		var x:=Vector2(basis.x.x,basis.x.z)*.4
		var z:=Vector2(basis.z.x,basis.z.z)*.4
		basis.x.y=clampf((local_y(offset+x)-local_y(offset-x))/.8,-.72,.72)
		basis.z.y=clampf((local_y(offset+z)-local_y(offset-z))/.8,-.72,.72)
	return Transform3D(basis,Vector3(offset.x,height,offset.y))

static func build(center:Vector3,radius:float,height:Callable,flat:=false,padding:=0.) -> ArrayMesh:
	var mid:=Vector2(center.x,center.z)
	var corner:=mid-Vector2.ONE*(radius+padding)
	var span:=Vector2i.ONE
	if not flat:
		corner=corner.floor()
		span=Vector2i((mid+Vector2.ONE*(radius+padding)).ceil()-corner)
	var stride:=span.x+1
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for z in span.y+1:
		for x in stride:
			var spot:=corner+Vector2(x,z)*((radius+padding)*2. if flat else 1.)
			var p:=spot-mid
			vertices.append(Vector3(p.x,height.call(spot)-center.y,p.y))
			uv.append(p/radius)
			if x==0 or z==0: continue
			var i:=z*stride+x
			indices.append_array(PackedInt32Array([i-stride-1,i-stride,i-1,i-1,i-stride,i]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=indices
	var surface:=new()
	surface.size=Vector2.ONE*radius*2.
	surface._stride=stride
	surface._flat=flat
	surface.points=vertices
	surface.triangles=indices
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return surface

# A character walking across a field must not lift the ring. Exclusions
# are kept for the rest of this patch, never for subsequent casts.
static func surface_y(space:PhysicsDirectSpaceState3D,ray:PhysicsRayQueryParameters3D,at:Vector3,above:float,below:float) -> float:
	ray.from=at+Vector3.UP*above
	ray.to=at-Vector3.UP*below
	var hit:=space.intersect_ray(ray)
	while not hit.is_empty():
		if hit.collider is StaticBody3D:
			return hit.position.y if hit.normal.y>.5 else INF
		var exclude:=ray.exclude
		exclude.append(hit.rid)
		ray.exclude=exclude
		hit=space.intersect_ray(ray)
	return INF
