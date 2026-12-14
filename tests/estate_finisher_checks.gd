extends SceneTree
## Isolated HUD and real combat tweens. Advance contacts explicitly so
## slow machines exercise the frames on both sides of a finishing hit.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Cues:=preload("res://games/princess/estate_combat_cues.gd")
const Beast:=Combat.Wildling
const AT:=Vector3(-12,15,-888)
var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var target_ring:=Node3D.new()
var combat:=Combat.new()
var cues:=Cues.new()
var combat_audio:=self
var hud:={"target_name":Label.new()}
var estate:={"outside":Node3D.new()}
var dungeons:=self
var roster:=[]
var _page:=""
var _zone:=false
var vault:=false
var health:=100
var impacts:=0

func active() -> bool: return vault
func _skills_ready() -> bool: return _page.is_empty()
func is_loading() -> bool: return false
func play(_id:StringName) -> void: impacts+=1
func _effect(mesh:Mesh,_color:Color,point:Vector3) -> MeshInstance3D:
	var view:=MeshInstance3D.new()
	view.mesh=mesh
	view.material_override=StandardMaterial3D.new()
	estate.outside.add_child(view)
	view.position=point
	return view

func _initialize() -> void:
	create_timer(8.).timeout.connect(func():quit(1))
	run.call_deferred()

func spawn(selected:bool) -> Beast:
	var unit:=Beast.new()
	unit.setup(AT if selected else AT+Vector3.RIGHT,5,8)
	unit.health=46
	estate.outside.add_child(unit)
	if selected:
		combat.target=unit
		hud.target_name.text=combat.caption()
		target_ring.show()
		cues._process(.016)
		cues._bars._selected.visible=true
	return unit

func pause_contact() -> Tween:
	var cue:Tween=get_processed_tweens().back()
	cue.pause()
	return cue

func finish(unit:Beast) -> Tween:
	combat.target=unit
	var dealt:=unit.health
	unit.health=0
	combat.contact(self,unit,dealt,Combat.Weapon.SWORD,4)
	var cue:=pause_contact()
	combat.target=null
	unit.hide()
	unit.free()
	return cue

func hit(unit:Beast,amount:int,delay:float,pet:="") -> Tween:
	unit.health-=amount
	cues.strike(unit,amount,Color.WHITE,delay,false,1.,AT+Vector3.BACK,false,pet)
	return pause_contact()

func run() -> void:
	cues._game=self
	for node in [player,camera,target_ring,estate.outside,hud.target_name]: root.add_child(node)
	player.position=AT+Vector3.BACK*2.
	camera.position=AT+Vector3.BACK*5.+Vector3.UP*2.
	# The selected wolf dies among other recipients on release of 落霞.
	var unit:=spawn(true)
	var visual:=unit.visual
	var before:String=combat.caption()
	_zone=true
	hud.target_name.text="松开释放"
	cues._process(.016)
	_zone=false
	var other:=finish(spawn(false))
	var strike:=finish(unit)
	var last:=finish(spawn(false))
	cues._process(.016)
	assert(cues.finisher_point()==AT and cues._bars.finishing.model==visual)
	assert(cues._bars.finishing.visible and hud.target_name.text==before and target_ring.visible)
	other.custom_step(.25)
	assert(cues.finisher_point()==AT and target_ring.visible)
	var delay:=Combat.contact_delay(Combat.Weapon.SWORD,4,0,player.position,AT)
	strike.custom_step(delay-.005)
	assert(cues.finisher_point()==AT and visual.is_visible_in_tree())
	strike.custom_step(.01)
	assert(not cues._bars.finishing and hud.target_name.text.is_empty() and not target_ring.visible)
	assert(visual.is_visible_in_tree() and visual.has_meta("finished") and combat.target==null)
	last.custom_step(.25)
	assert(impacts==3)
	# An earlier projectile lands on the retained model. A late moth and
	# a late player hit join the final numbers, with just one contact sound.
	cues._fly.clear()
	unit=spawn(true)
	var early:=hit(unit,7,.04)
	var late:=hit(unit,8,.4)
	var pet:=hit(unit,11,.32,"star_moth")
	strike=finish(unit)
	cues._process(.016)
	assert(hud.target_name.text==before)
	early.custom_step(.05)
	assert("39 /" in hud.target_name.text and cues._fly[0].caption=="7")
	assert(cues._fly[0].point.distance_to(AT)<5.)
	strike.custom_step(.25)
	late.custom_step(.5)
	pet.custom_step(.5)
	assert(impacts==5 and cues._fly.size()==3)
	assert(cues._fly[1].pet_id=="star_moth" and cues._fly[1].caption=="11")
	assert(cues._fly[2].pet_id=="" and cues._fly[2].caption=="28")
	for action in ["escape","target","page","zone","vault","travel"]:
		strike=finish(spawn(true))
		assert(cues.finisher_point()==AT)
		match action:
			"escape": assert(cues.clear_finisher() and not cues.clear_finisher())
			"target":
				combat.target=spawn(false)
				hud.target_name.text=combat.caption()
			"page": _page="bag"
			"zone":
				_zone=true
				hud.target_name.text="瞄准"
			"vault": vault=true
			"travel": player.position+=Vector3.RIGHT*90.
		assert(not cues.finisher_point().is_finite())
		if _zone: assert(hud.target_name.text=="瞄准")
		_zone=false
		_page=""
		vault=false
		player.position=AT+Vector3.BACK*2.
		strike.custom_step(.25)
		if combat.target:
			assert(hud.target_name.text==combat.caption() and target_ring.visible)
			combat.target.free()
			combat.target=null
		assert(not cues.finisher_point().is_finite())
	cues.free()
	print("ESTATE_FINISHER_OK contact, selected area victim, pending hits, pet attribution and cancellation")
	quit()
