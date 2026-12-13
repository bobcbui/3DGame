extends SceneTree

const Beast := preload("res://games/princess/princess_wildling.gd")
const Catalog := Beast.Fauna

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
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
				assert(pattern.visible and pattern.covers(target) and not beast.combat_hint().is_empty())
				assert(pattern.step(beast,target+Vector3.RIGHT*20.,true,1.6)==0)
				assert(not pattern.visible)
				beast.recovery=0
				pattern.step(beast,target,true,.05)
				assert(pattern.step(beast,target,true,1.6)>0)
				assert(not pattern.visible)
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
	assert(tiers==[30,10,8])
	print("ESTATE_FAUNA_OK ",tiers)
	quit()
