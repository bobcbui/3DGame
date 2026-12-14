extends SceneTree

const Beast := preload("res://games/princess/princess_wildling.gd")
const Catalog := Beast.Fauna
const Herds := preload("res://games/princess/estate_herds.gd")
const Store := preload("res://scripts/space_inventory.gd")

func _initialize() -> void:
	# An assertion stops the deferred verification before its final quit().
	create_timer(15.,true,false,true).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify_herds() -> void:
	var store:=Store.new()
	var herds:=Herds.new()
	herds.setup(store)
	assert(herds.habitats.size()==55)
	for kind in Catalog.SPECIES.size():
		if kind in [6,Catalog.ELDER,Catalog.NINE_TAILS,Catalog.WYRM]: continue
		assert(herds.habitats.has(kind),Catalog.SPECIES[kind][0])
		var point:=herds.habitats[kind]
		assert(Herds.Geo.playable(point) and Herds.Geo.biome(point)>=0)
		if Catalog.tier(kind)!=Catalog.Tier.BOSS:
			assert(herds.route_packs[herds.route_sites.find_key(point)].slice(0,3).has(kind))
	for row: Array in Herds.GUARDIANS.values():
		var species: int=row[1]
		if species==Beast.TIGER: continue
		var zone:=Herds.Geo.biome(row[0])
		var previous:=int(store.preference("practice_credits",4))
		var slip:={"boss":true,"species":species,"region":zone,"level":row[2]}
		for i in 2: assert(store.claim_hunt(str(species),slip))
		assert(store.preference("practice_credits",0)==previous+3+zone)
		assert(store.preference("beast_counts",{})[str(species)]==1)
		assert(not store.data.awards.has("estate_crystal_carbine_unlocked"))
	assert(store.preference("boss_count",0)==3)
	assert(store.preference("star_crystals",0)==0)

func verify() -> void:
	verify_herds()
	var names := {}
	var tiers := [0,0,0]
	var actors: Array[Beast] = []
	for kind in Catalog.SPECIES.size():
		var row: Array=Catalog.SPECIES[kind]
		assert(not names.has(row[0]))
		names[row[0]]=true
		tiers[Catalog.tier(kind)]+=1
		var beast:=Beast.new()
		beast.setup(Vector3(kind*8,0,0),kind,10)
		root.add_child(beast)
		actors.append(beast)
		var surfaces:=beast.visual.find_children("*","MeshInstance3D",true,false)
		assert(not surfaces.is_empty())
		if kind in Beast.CRESTED:
			var tag: Array=Beast.Crested.CRESTS[Beast.CRESTED[kind]]
			assert(beast.visual.has_node(tag[0]) and surfaces.size()>6)
			assert(beast.visual.find_child("Mantle",true,false) is MeshInstance3D)
			Beast.Crested.pose(beast.visual,.1,1.5)
		if kind>=Catalog.LEGACY_COUNT:
			assert(beast.rig and surfaces.size()>=2)
			for part: MeshInstance3D in surfaces:
				for i in part.mesh.get_surface_count():
					var mat:=part.mesh.surface_get_material(i) as StandardMaterial3D
					assert(mat and mat.vertex_color_use_as_albedo)
			beast.rig.pose(.7,1.15,true)
			beast.rig.pose(.1,0,false)
			beast.in_vault=true
			var pattern:=beast.attack
			var target:=beast.position+Vector3.BACK*minf(2.,beast.attack_range*.84)
			for rage in [false,true]:
				beast.health=1 if rage else beast.maximum
				beast.recovery=0
				assert(pattern.step(beast,target,true,.1)==0)
				assert(pattern.visible and pattern.covers(target),row[0])
				assert(beast.warmup==pattern.windup and beast.warmup>0.,row[0])
				var title:String=pattern.NAMES[pattern.move]
				if pattern.move==Catalog.Move.RING and pattern.covers(beast.position):
					title="近身震荡"
				assert(not title.is_empty() and pattern.tier==Catalog.tier(kind),row[0])
				assert(pattern.move_title()==title,row[0])
				# Vault bosses have a separate cast bar. The same cast in
				# the field must still show its name beside the target.
				if pattern.tier==Catalog.Tier.BOSS:
					assert(beast.combat_hint().is_empty(),row[0])
					beast.in_vault=false
				assert(title in beast.combat_hint(),row[0])
				beast.in_vault=true
				assert(pattern.step(beast,target+Vector3.RIGHT*20.,true,1.6)==0)
				assert(not pattern.visible)
				beast.recovery=0
				pattern.step(beast,target,true,.05)
				assert(pattern.step(beast,target,true,1.6)>0)
				assert(not pattern.visible)
			if pattern.move in [Catalog.Move.TIDE,Catalog.Move.RING]:
				pattern.cast(beast.position,target,false,false,true)
				assert(not pattern.covers(beast.position+Vector3.RIGHT*1.80))
				assert(pattern.covers(beast.position+Vector3.RIGHT*1.86))
				assert(not pattern.covers(beast.position+Vector3.RIGHT*9.))
				if pattern.move==Catalog.Move.RING:
					assert(pattern.move_title()=="外环震荡")
					pattern.cast(beast.position,target,false,true,true)
					assert(pattern.covers(beast.position) and pattern.move_title()=="近身震荡")
			beast.recovery=0.
			pattern.step(beast,target,true,.05)
			assert(pattern.step(beast,target,false,.05)==0 and not pattern.visible)
		assert(beast.visual.position.y>=0)
	await physics_frame
	await physics_frame
	for beast in actors:
		var target:=beast.position+Vector3.UP*Catalog.aim_height(beast.kind)
		var query:=PhysicsRayQueryParameters3D.create(target+Vector3.BACK*4,target,Beast.LAYER)
		var hit:=beast.get_world_3d().direct_space_state.intersect_ray(query)
		assert(hit.get("collider")==beast,str(beast.name))
	var fox: Beast = actors[11]
	var friend: Beast = actors[10]
	var hero := fox.position+Vector3.BACK*fox.stand_off
	friend.position = fox.position+Vector3.RIGHT*.5
	var steer := fox._spacing(hero,{10:friend,11:fox})
	assert(steer.x<0 and absf(steer.z)<.001)
	assert(fox._spacing(fox.position,{}).length()>1.)
	fox.attack.target = hero
	fox.warmup = .07
	assert(fox.attack.motion(fox,Vector3.BACK*5).length()<.001)
	assert(tiers==[38,13,8])
	print("ESTATE_FAUNA_OK ",tiers)
	quit()
