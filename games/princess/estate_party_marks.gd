extends RefCounted
## One live field mark per player. The room host resolves the target and sender.
const Geo:=preload("res://games/princess/estate_survey.gd")
const Trails:=preload("res://games/princess/estate_trails.gd")
var active := {}
var expiry := {}
var labels := {}

func request(game,on_map: bool) -> void:
	var dest: Vector2=game.hud._waypoints[int(game.hud.chart.inside)] if on_map else Vector2.INF
	if on_map and not dest.is_finite():
		game._note("先在舆图上点选集合地点")
		return
	var data:={"type":"集合","point":dest}
	var selected:Node3D=game.combat.target
	if not on_map and is_instance_valid(selected) and selected.has_meta("space_wolf"):
		data={"type":"猎物","animal":int(selected.get_meta("space_wolf"))}
	elif not on_map:
		var eye: Vector3=game.camera.global_position
		var hit: Dictionary=game._trace(eye,eye-game.camera.global_basis.z*75.0)
		var target: Variant=hit.get("collider")
		var me: Vector3=game.player.global_position
		var touch: Vector3=hit.get("position",me)
		var clue:=Trails.clue(Vector2(touch.x,touch.z),4.5)
		if clue.x<0: clue=Trails.clue(Vector2(me.x,me.z),7)
		if is_instance_valid(target) and target.has_meta("space_wolf"):
			data={"type":"猎物","animal":int(target.get_meta("space_wolf"))}
		elif clue.x>=0:
			data={"type":"线索","region":clue.x,"stage":clue.y}
		else: data.point=Vector2(touch.x,touch.z)
	game.activities.request(game,"party_mark",data)

func accept(game,values: Dictionary,actor: String,from: Vector3) -> void:
	var kind:=str(values.get("type",""))
	var point: Vector2
	var title:=kind
	var animal: int=-1
	match kind:
		"猎物":
			animal=int(values.get("animal",-1))
			var prey: Variant=game.activities.animal(animal)
			if not is_instance_valid(prey) or from.distance_to(prey.position)>80: return
			point=Vector2(prey.position.x,prey.position.z)
			title=prey.SPECIES[prey.kind][0]
		"线索":
			var region:=int(values.get("region",-1))
			var stage:=int(values.get("stage",-1))
			if region not in range(Trails.TRAILS.size()) or stage not in range(Trails.TRAILS[region].size()): return
			point=Trails.TRAILS[region][stage]
			if point.distance_to(Vector2(from.x,from.z))>85: return
			title=Trails.NAMES[region]
		"集合":
			if not values.get("point") is Vector2: return
			point=values.point
			if not Geo.can_explore(point): return
			title="集合点"
		_: return
	var who:=str(game.room.members.get(actor,{}).get("name",game.character_data.name)).left(24)
	var revised:=active.duplicate(true)
	revised[actor]={"kind":kind,"title":title,"name":who,"point":point,"animal":animal}
	expiry[actor]=Time.get_ticks_msec()+45000
	apply(game,revised)
	game.activities._share(game,"party_marks",active)

func apply(game,values: Dictionary) -> void:
	active=values.duplicate(true)
	for actor in labels.keys():
		if not active.has(actor):
			labels[actor].queue_free()
			labels.erase(actor)
	for actor: String in active:
		if not labels.has(actor):
			labels[actor]=game.estate._placard(game.estate.outside,"",Vector3.ZERO,Color("a4efea"),130,true)
	update_display(game)

func update_display(game) -> void:
	if active.is_empty() and not game.hud.marks_readout.visible and game.hud.mini.party_marks.is_empty(): return
	var map_marks:={}
	var my_pos: Vector3=game.player.position
	var captions:=PackedStringArray()
	for actor: String in active:
		var row: Dictionary=active[actor]
		var p: Vector2=row.point
		var prey: Variant=game.activities.animal(int(row.animal))
		if is_instance_valid(prey): p=Vector2(prey.position.x,prey.position.z)
		var label: Label3D=labels[actor]
		label.position=game.estate.ground(p)+Vector3.UP*2.70
		if row.kind=="集合": label.position.y=maxf(label.position.y,Geo.surface_water(p)+1.65)
		var caption:="%s · %s" % [row.name,row.title]
		var distance:=roundi(Vector2(my_pos.x,my_pos.z).distance_to(p))
		label.text="%s  %d 米" % [caption,distance]
		map_marks[actor]={"point":p,"title":caption}
		captions.append("%s  %d 米" % [caption,distance])
	game.hud.marks_readout.text="\n".join(captions)
	game.hud.marks_readout.visible=not captions.is_empty()
	for chart in [game.hud.mini,game.hud.chart]:
		if chart.party_marks!=map_marks:
			chart.party_marks=map_marks
			chart.queue_redraw()

func prune(game) -> void:
	var revised:=active.duplicate()
	for actor: String in active:
		var row: Dictionary=active[actor]
		var gone: bool=row.kind=="猎物" and not is_instance_valid(game.activities.animal(int(row.animal)))
		if gone or Time.get_ticks_msec()>=int(expiry.get(actor,0)) or (actor!=game.inventory.player_id() and not game.room.members.has(actor)):
			revised.erase(actor)
			expiry.erase(actor)
	if revised.size()!=active.size():
		apply(game,revised)
		game.activities._share(game,"party_marks",active)
