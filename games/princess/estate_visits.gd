extends RefCounted
## Interior coordinates are private to the visitor. Map, travel and network
## presence continue to use the doorstep until the return transition finishes.
const Sill := preload("res://games/princess/estate_threshold.gd")
const Interior := preload("res://games/princess/estate_interior.gd")
const ORIGIN := Vector3(0,-360,0)
var interior: Interior
var returning := Vector3.ZERO
var facing := 0.0
var pending: Sill
var doorway: Node3D
var curtain: ColorRect
var elapsed := 0.0

func active() -> bool:
	return is_instance_valid(interior)

func crossing() -> bool:
	return is_instance_valid(curtain)

static func closest(game) -> Sill:
	var nearest: Sill
	var limit:=3.1*3.1
	var foot: Vector3=game.player.global_position
	for sill: Sill in game.get_tree().get_nodes_in_group(Sill.GROUP):
		var d:=foot-sill.global_position
		if absf(d.y)>1.85 or d.length_squared()>limit: continue
		if d.dot(sill.global_basis.z.normalized())<-.25 or not game.estate.is_ancestor_of(sill): continue
		nearest=sill
		limit=d.length_squared()
	return nearest

func near(game) -> String:
	if crossing(): return ""
	var at: Vector3=game.player.global_position
	if at.distance_to(interior.front.global_position)<2.45: return "visit_exit"
	if not interior.partition.opened and at.distance_to(interior.partition.global_position)<2.1: return "visit_inner"
	if at.distance_to(interior.host.global_position)<2.25 and at.z>-1.35: return "visit_host"
	return ""

func prompt(game,key: String) -> String:
	match key:
		"visit_enter":
			var door:=closest(game)
			if door: return "F  推门进入 · "+door.title
		"visit_exit": return "F  推门回到街上"
		"visit_inner": return "F  推开"+interior.back_room+"的门"
		"visit_host": return "F  交谈 · "+interior.speaker
	return ""

func interact(game,key: String) -> void:
	if crossing(): return
	match key:
		"visit_enter":
			pending=closest(game)
			if not pending: return
			if not game._trial.is_empty(): game._return_trial()
			returning=game.player.global_position
			facing=game.yaw
			# Reveal the hinged leaf and the dark recess over the baked front.
			doorway=Node3D.new()
			game.estate.add_child(doorway)
			var basis:=pending.global_basis.orthonormalized()
			var size:=pending.global_basis.get_scale()
			doorway.global_transform=Transform3D(basis,pending.global_position+basis.z*.11)
			var inset:=MeshInstance3D.new()
			var slab:=BoxMesh.new()
			var height:=clampf(2.27*size.y,2.22,3.55)
			var width:=clampf(pending.width*size.x,1.18,3.28)
			slab.size=Vector3(width,height,.06)
			inset.mesh=slab
			var paint:=StandardMaterial3D.new()
			paint.albedo_color=Color("241d22")
			inset.material_override=paint
			inset.position=Vector3(0,height*.5,0)
			doorway.add_child(inset)
			var leaf:=Interior.hinged(doorway,Vector3.BACK*.14)
			leaf.scale=Vector3(width/2.08,height/2.82,1)
			game._open_door(leaf,1)
			_fade(game)
		"visit_inner":
			game._open_door(interior.partition,game.player.position.z-interior.partition.global_position.z)
		"visit_exit":
			game._open_door(interior.front,-1)
			_fade(game)
		"visit_host":
			_record(game,"residents_met")
			game._show("talk",interior.speaker,interior.dialogue)

func _record(game,field: String) -> void:
	var ids: Dictionary=game.inventory.preference(field,{}).duplicate()
	if ids.has(interior.address): return
	ids[interior.address]=true
	if not game.inventory.set_preference(field,ids): game._note("无法记录拜访进度")

func _fade(game) -> void:
	elapsed=0.0
	curtain=ColorRect.new()
	curtain.color=Color(0,0,0,0)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.hud.add_child(curtain)
	game.player.velocity=Vector3.ZERO

func step(game,delta: float) -> void:
	if not crossing():
		interior.host.animate(delta,0,true)
		return
	game.character.animate(delta,0,true)
	var last:=elapsed
	elapsed+=delta
	curtain.color.a=smoothstep(.38,.70,elapsed)*(1.0-smoothstep(.75,1.04,elapsed))
	if last<.73 and elapsed>=.73:
		if active():
			leave(game)
		elif is_instance_valid(pending):
			interior=Interior.new()
			interior.position=ORIGIN
			game.estate.add_child(interior)
			interior.build(game,pending)
			_record(game,"addresses_visited")
			game.indoors=true
			game.combat.clear()
			game.weapon_hand.hide()
			game._walk_to(ORIGIN+Vector3(0,.05,4.15))
			game._note(interior.title+" · 靠近居民按 F 交谈")
		if is_instance_valid(doorway): doorway.queue_free()
		pending=null
	if elapsed>=1.04:
		curtain.queue_free()
		curtain=null
		game._refresh()

func leave(game) -> void:
	if not active(): return
	game._clear_weapon_input()
	game.combat.clear()
	game._walk_to(returning,facing)
	game.indoors=game.estate.in_residence(returning)
	game.weapon_hand.visible=not game.indoors
	interior.queue_free()
	interior=null
	game._note("已回到门外")
