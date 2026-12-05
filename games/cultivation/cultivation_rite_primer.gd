extends Node3D
## The gate repeats the same planar shapes and windup used by the guardian.
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
var kinds: Array[String] = []
var index := 0
var elapsed := 0.0
var ink := StandardMaterial3D.new()
var marker := MeshInstance3D.new()
var caption := Label3D.new()
var vine := MeshInstance3D.new()

func setup(primary: String, second := "") -> void:
	kinds.append(primary)
	if not second.is_empty():
		kinds.append(second)
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = ink
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	var hoop := TorusMesh.new()
	hoop.inner_radius=0.98
	hoop.outer_radius=1.04
	vine.mesh=hoop
	vine.material_override=ink
	vine.position.y=.14
	add_child(vine)
	caption.font = preload("res://assets/ui_font.ttc")
	caption.font_size = 28
	caption.pixel_size = 0.008
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.position = Vector3(0,2,0)
	caption.visibility_range_end = 22
	add_child(caption)
	_draw_step()

func _draw_step() -> void:
	var kind := kinds[index]
	var zones := Rites.zones(kind,1,Vector3.ZERO,Vector2.DOWN,Vector3(0,0,2.2))
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zone in zones:
		var origin: Vector3 = zone.origin
		if zone.shape == "strip":
			var axis := Vector2(sin(zone.angle),cos(zone.angle))
			var long := axis * float(zone.extent)
			var side := axis.orthogonal() * float(zone.width)
			_quad(brush,origin,-long-side,-long+side,long+side,long-side)
		else:
			for i in 48:
				var a := Vector2.from_angle(i*TAU/48.0)
				var b := Vector2.from_angle((i+1)*TAU/48.0)
				_quad(brush,origin,a*float(zone.inner),b*float(zone.inner),b*float(zone.radius),a*float(zone.radius))
	marker.mesh = brush.commit()
	caption.text = "阵前留影 · " + str(Rites.spec(kind,1).name)
	elapsed = 0
	ink.albedo_color = Color(0.45,0.93,0.76,0.22)

func _quad(brush: SurfaceTool, origin: Vector3, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	for v: Vector2 in [a,b,c,a,c,d]:
		brush.add_vertex(origin+Vector3(v.x,0.10,v.y))

func _process(delta: float) -> void:
	if kinds.is_empty():
		return
	elapsed += delta
	var windup := float(Rites.spec(kinds[index],1).time)
	vine.visible=kinds[index]=="grove" and elapsed<windup
	if vine.visible:
		var span:=lerpf(2.9,1.05,clampf(elapsed/windup,0,1))
		vine.scale=Vector3(span,1,span)
	var rest:=Rites.AFTERGLOW if kinds.size()>1 and index==0 else 1.35
	if elapsed > windup + rest:
		index = (index+1) % kinds.size()
		_draw_step()
	elif elapsed <= windup:
		ink.albedo_color = Color(0.42,0.9,0.75,lerpf(0.18,0.7,elapsed/windup))
	else:
		ink.albedo_color = Color(1.0,0.78,0.32,clampf(1.0-(elapsed-windup)*2.7,0,1))
