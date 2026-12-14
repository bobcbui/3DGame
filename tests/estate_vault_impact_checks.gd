extends SceneTree
## Check the actual combat bridge on a flat floor, with and without a dodge.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Beast:=Combat.Wildling
const Audio:=preload("res://games/princess/estate_combat_audio.gd")
const F:=Beast.Fauna
const DT:=1./60.
const BASE:=Vector3(0,-360,0)

var player:=Node3D.new()
var arena:=Node3D.new()
var combat_audio:=Audio.new()
var dungeons
var cues
var character
var motion
var health:=100
var reactions:=0
var dodges:=0

func _initialize() -> void:
	create_timer(20.).timeout.connect(func(): quit(1))
	run.call_deferred()

func play_hit_response(taken:int,guarded:bool) -> void:
	assert(taken==28 and not guarded)
	reactions+=1

func defend(harm:int,taken:int) -> void:
	assert(harm==taken and taken>0)

func evaded() -> void:
	dodges+=1

func check(kind:int,dodge:bool) -> void:
	var combat:=Combat.new()
	combat.gear=Combat.Gear.new(Combat.Gear.Inventory.new())
	var boss:=Beast.new()
	boss.in_vault=true
	boss.setup(BASE,kind,20)
	root.add_child(boss)
	player.position=BASE+Vector3.BACK*5.
	health=100
	dodges=0
	reactions=0
	var attack:=boss.attack
	combat.step_foe(self,boss,DT)
	assert(attack.visible and attack.covers(player.position))
	assert(attack.material_override is ShaderMaterial)
	var clock:=attack.material_override as ShaderMaterial
	await process_frame
	await process_frame
	var areas:=attack.impacts.duplicate()
	var ticks:=ceili(attack.windup/DT)
	for i in range(1,ticks+1):
		if dodge and i==ticks-4:
			player.position=BASE+Vector3(6.,0.,2.)
			combat.motion_left=.16
			combat.evasive=true
			assert(not attack.covers(player.position))
		combat.step_foe(self,boss,DT)
		assert(areas==attack.impacts)
		if i<ticks:
			var progress:float=clock.get_shader_parameter("progress")
			assert(absf(progress-i*DT/attack.windup)<.0001)
			assert(health==100 and arena.get_child_count()==0)
	assert(not attack.visible and arena.get_child_count()==1)
	assert(health==(100 if dodge else 72))
	assert(reactions==int(not dodge) and dodges==int(dodge))
	var fx:=arena.get_child(0) as MultiMeshInstance3D
	assert(fx and fx.multimesh.instance_count==areas.size())
	for i in areas.size():
		var hit:Vector4=areas[i]
		# The dummy renderer discards MultiMesh buffers. Verify the layout
		# function directly there, and the uploaded data on the GPU run.
		var xf:=Combat.VaultBurst.placement(attack,i,fx.global_position)
		if DisplayServer.get_name()!="headless":
			assert(xf.is_equal_approx(fx.multimesh.get_instance_transform(i)))
		var at:=fx.to_global(xf.origin)
		assert(Vector2(at.x,at.z).distance_to(Vector2(hit.x,hit.y))<.0001)
		assert(absf(xf.basis.x.length()-hit.z)<.0001)
	for i in 82: await process_frame
	assert(not is_instance_valid(fx) and arena.get_child_count()==0)
	boss.free()

func run() -> void:
	for node in [player,arena,combat_audio]: root.add_child(node)
	arena.position=BASE
	dungeons=self
	character=self
	cues=self
	motion=self
	var floor_body:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	col.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(col)
	root.add_child(floor_body)
	floor_body.position=BASE
	await physics_frame
	for kind in [F.ELDER,F.NINE_TAILS,F.WYRM]:
		await check(kind,false)
		await check(kind,true)
	for cue in [&"omen",&"moon",&"roots",&"magma"]: assert(combat_audio._cache.has(cue))
	print("ESTATE_VAULT_IMPACT_OK 6 casts, timing, damage, dodge, positions, cleanup")
	quit()
