extends Node3D

const Book := preload("res://games/cultivation/cultivation_opening_book.gd")
const RidgeView := preload("res://games/cultivation/cultivation_ridge_view.gd")
const Road := RidgeView.Road
const Room := RidgeView.Room
const Hook := RidgeView.VineHook
const Summit := preload("res://games/cultivation/cultivation_yunling.gd")
const Landmark := preload("res://scripts/landmark.gd")
const BELL_FRAME := preload("res://games/cultivation/assets/models/sect_bell_frame.glb")
const BELL_CASTING := preload("res://games/cultivation/assets/models/sect_bronze_bell.glb")
const LANDING := preload("res://games/cultivation/assets/models/north_trestle_landing.glb")
const TRESTLE := preload("res://games/cultivation/assets/models/north_trestle.glb")
var game
var bridge: RidgeView
var beam: Node3D
var knot: Node3D
var deck: Node3D
var bell: Node3D
var bell_body: Node3D
var plaques: Node3D
var clues: Array[Node3D]=[]
var discoveries := {}
var candidates := {}
var winch: Node3D
var bucket: Node3D
var crank_tween: Tween
var clinic: Node3D
var ceremony_roster := ""

func foot(p: Vector2) -> Vector3:
	return Vector3(p.x,game.landscape.road_height_at(p.x,p.y),p.y)

func prop(id: String,p: Vector2) -> Node3D:
	return Road._anchor(self,id,foot(p))

func build(session) -> void:
	game=session
	bell=prop("OpeningBell",Book.BELL)
	# Align the sill with the contour so both stone feet meet the sloping yard.
	var normal:=Summit.floor_normal(Book.BELL)
	if Vector2(normal.x,normal.z).length_squared()>.001:
		bell.rotation.y=atan2(normal.x,normal.z)
	Landmark.place(bell,BELL_FRAME,Vector3.ZERO)
	bell_body=Landmark.place(bell,BELL_CASTING,Vector3.UP*2.43)
	Road._caption(bell,"开山钟",3.82,Color("ffe2a2"))
	var stack:=prop("HuawuTimber",Book.TIMBER)
	for i in 4:
		var at:=Vector3(-1.5,.18+(i%2)*.23,-.65+(i/2)*.6)
		Road._rod(stack,at,at+Vector3.RIGHT*2.8,.15,Room.material("9e7454"))
	Road._caption(stack,"花坞木料",1.30,Color("f8dbac"))
	bridge=RidgeView.new()
	bridge.name="NorthernTrestle"
	add_child(bridge)
	bridge.structure=Node3D.new()
	bridge.add_child(bridge.structure)
	var a:=bridge_end(false)
	var b:=bridge_end(true)
	var direction:=a.direction_to(b)
	for end: Vector3 in [a,b]:
		bridge.floor_between(end-direction*.65,end+direction*.65,2.05,"888470")
	for side: float in [-1,1]:
		var lateral:=Vector3(direction.z,0,-direction.x)*side*.87
		for end: Vector3 in [a,b]:
			Road._rod(bridge,end+lateral-Vector3.UP*.7,end+lateral+Vector3.UP*.88,.095,Room.material("806343"))
	beam=Road._anchor(bridge,"OriginalBeam",(a+b)*.5)
	var timber:=Road._block(beam,Vector3.ZERO,Vector3(.38,.32,a.distance_to(b)-.55),Room.material("825538"))
	timber.basis=Basis.looking_at(b-a,Vector3.UP)
	knot=Hook.mount(beam,Vector3.UP*.3)
	deck=bridge.structure
	var exit_point:=foot(Book.BRIDGE_EXIT)+Vector3.UP*.09
	lay_span(b,exit_point,LANDING,3.5,2.15)
	lay_span(a,b,TRESTLE,14.0,2.08)
	for i in 3:
		var track:=prop("NorthEvidence"+str(i),Book.TRACKS[i])
		clues.append(track)
		for j in 6:
			var loc:=Vector3((j%2)*.4,.045,j*.31)
			var p: Vector2=Book.TRACKS[i]+Vector2(loc.x,loc.z)
			loc.y+=foot(p).y-track.position.y
			Road._round(track,loc,Vector3(.22,.065,.28),Room.material("725c47"))
			for toe in 3: Road._round(track,loc+Vector3((toe-1)*.085,.01,-.14),Vector3(.07,.04,.10),Room.material("715944"))
		Road._rod(track,Vector3(-.6,.16,0),Vector3(.28,.3,.65),.07,Room.material("95744f"))
		if i==1:
			for j in 9:
				var p: Vector2=Book.TRACKS[i]+Vector2(sin(j*3.5)*.65,.1+j*.18)
				Road._round(track,foot(p)-track.position+Vector3.UP*.05,Vector3(.24,.06,.26),Room.material("624c37"))
		if i==2:
			for j in 3:
				Road._rod(track,Vector3(.31*j,.09,-.36*j),Vector3(.3+.34*j,.52,-.6*j),.065,Room.material("856951"))
		Road._caption(track,"兽径的痕迹",1.25,Color("ffdb9c"))
	clinic=prop("FerryClinic",Book.CLINIC+Vector2(1.6,.35))
	Road._block(clinic,Vector3.UP*.78,Vector3(1.55,.12,.71),Room.material("a87c54"))
	for x: float in [-.57,.57]: Road._block(clinic,Vector3(x,.39,0),Vector3(.15,.78,.49),Room.material("816347"))
	for i in 3:
		Road._drum(clinic,Vector3((i-1)*.31,1.0,.07),.10,.13,.27,Room.material(["75a397","c6ae89","9a7d9d"][i]),10)
	Road._rod(clinic,Vector3(.7,0,-.45),Vector3(.7,2.14,-.45),.055,Room.material("866d4a"))
	Road._block(clinic,Vector3(.47,1.84,-.45),Vector3(.5,.68,.04),Room.material("76a795"))
	Road._caption(clinic,"禾音 · 旬首义诊",2.18,Color("d5efbe"))
	for id: String in Book.FINDS:
		var site:=prop("FieldFind_"+id,Book.FINDS[id].point)
		discoveries[id]=site
		match id:
			"yu":
				Road._block(site,Vector3(0,.52,0),Vector3(1.46,.93,.43),Room.material("81684f"))
				winch=Road._anchor(site,"Drum",Vector3(0,1.04,.30))
				bucket=Road._anchor(site,"Bucket",Vector3(.92,.14,.15))
				Road._drum(bucket,Vector3.UP*.19,.21,.16,.35,Room.material("a0805c"),9)
				Road._rod(site,Vector3(.92,.14,.15),Vector3(.92,1.60,.15),.028,Room.material("a69571"))
				Road._build_wheel(winch,0.0,Room.material("a98755"),Room.material("50675d"),Room.material("c1a36a"))
			"lan":
				for i in 6:
					var a2:=Vector3(cos(i*TAU/6),.12,sin(i*TAU/6))*.88
					Road._rod(site,a2,a2.rotated(Vector3.UP,-TAU/6),.035,Room.material("74c9be"))
			"ning":
				for i in 5: Road._round(site,Vector3(i*.24,.08,sin(i)*.23),Vector3(.18,.07,.29),Room.material("855b41"))
		Road._caption(site,Book.FINDS[id].name,1.48,Color("f9d79e"))

func lay_span(a: Vector3,b: Vector3,asset: PackedScene,design_length: float,width: float) -> void:
	var span:=b-a
	var basis_along:=Basis.looking_at(span,Vector3.UP)
	var model:=Landmark.place(deck,asset,a)
	model.basis=basis_along.scaled_local(Vector3(1,1,span.length()/design_length))
	var bed:=Road._anchor(deck,"WalkableSurface",(a+b)*.5-Vector3.UP*.10)
	bed.basis=basis_along
	RidgeView.walking_surface(bed,width,span.length()+.035)

func bridge_end(north: bool) -> Vector3:
	var p:=Book.BRIDGE_B if north else Book.BRIDGE_A
	return Vector3(p.x,game.landscape.ground_height(p.x,p.y)+(.57 if north else .075),p.y)

func sync(book: Book,animate_lift: bool=false) -> void:
	var mid:=bridge_end(false).lerp(bridge_end(true),.5)
	var hanging:=mid+Vector3(0,-2.25,0)
	if animate_lift:
		var tween:=create_tween().set_parallel(true)
		tween.tween_property(beam,"position",mid-Vector3.UP*.26,.50)
		tween.tween_property(beam,"rotation:z",0,.50)
	else:
		beam.position=mid-Vector3.UP*.26 if book.lifted else hanging
		beam.rotation.z=0 if book.lifted else .54
	knot.visible=not book.lifted
	deck.visible=book.lifted
	for body: StaticBody3D in deck.find_children("*","StaticBody3D",true,false): body.collision_layer=1 if book.lifted else 0
	refresh_tracks(book)
	clinic.visible=book.rite==Book.Rite.COMPLETE and "he" in book.invited and book.clinic_day()
	for id: String in discoveries: discoveries[id].visible=book.follower==id or id in book.finds
	for id: String in Book.NOVICES:
		var actor: Node3D=candidates.get(id)
		var p:=book.novice_point(id)
		if actor==null:
			var row: Dictionary=Book.NOVICES[id]
			actor=game.landscape._spawn_actor("opening_"+id,p,{"name":row.name+" · "+row.role,"outfit_color":row.color},.4,Color("f8ddb1"))
			candidates[id]=actor
		actor.get_parent().show()
		if actor.get_meta("post",Vector2.INF)!=p:
			actor.get_parent().position=foot(p)
			actor.set_meta("post",p)
	if book.rite==Book.Rite.COMPLETE and ceremony_roster!=book.roster():
		ceremony_roster=book.roster()
		plaques=prop("FoundingNameplates",Vector2(-96,-230.6))
		for i in book.invited.size():
			var id:=book.invited[i]
			var at:=Vector3((i-1)*.68,1.2,0)
			Road._rod(plaques,at-Vector3.UP*1.2,at,.055,Room.material("795b42"))
			Road._block(plaques,at,Vector3(.63,.38,.085),Room.material("6c5146"))
			var label:=Label3D.new()
			label.font=Road.FONT
			label.text=Book.NOVICES[id].name
			label.pixel_size=.006
			label.font_size=30
			label.position=at+Vector3.BACK*.05
			label.modulate=Color("ffe2ad")
			plaques.add_child(label)

func refresh_tracks(book: Book) -> void:
	for i in clues.size(): clues[i].visible=book.visible_evidence(i)

func _process(delta: float) -> void:
	var camera:=get_viewport().get_camera_3d()
	if camera==null or game.opening.photo_busy: return
	for id: String in candidates:
		var person: Node3D=candidates[id]
		if not person.get_meta("walking",false) and person.global_position.distance_squared_to(camera.global_position)<625:
			game.landscape._animate_actor(person,delta)

func draw_water() -> void:
	if crank_tween and crank_tween.is_valid(): crank_tween.kill()
	crank_tween=create_tween().set_parallel(true)
	bucket.position.y=.14
	crank_tween.tween_property(winch,"rotation:x",TAU,1.25).as_relative()
	crank_tween.tween_property(bucket,"position:y",1.09,1.25)
	crank_tween.chain().tween_property(bucket,"position:y",.14,.85).set_delay(.75)

func ring() -> void:
	var t:=create_tween()
	for angle: float in [.32,-.22,.13,0]: t.tween_property(bell_body,"rotation:z",angle,.19)
