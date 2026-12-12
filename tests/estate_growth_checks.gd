extends SceneTree

const Store := preload("res://scripts/space_inventory.gd")
const Armory := preload("res://games/princess/estate_armory.gd")

func _initialize() -> void:
	var store := Store.new()
	var gear := Armory.new(store)
	assert(store.hunter_level()==1 and gear.power("sword")==100)
	assert(store.claim_hunt("one",{"level":2}))
	assert(store.claim_hunt("one",{"level":2}))
	assert(store.preference("hunt_count",0)==1 and store.hunter_level()==2)
	assert(store.set_preference("star_crystals",65))
	assert(not gear.refine("sword"))
	for rank in range(2,21):
		assert(store.set_preference("hunter_xp",Store.xp_for(rank)-1))
		assert(store.hunter_level()==rank-1)
		Store.add_experience(store.data.settings,1)
		assert(store.hunter_level()==rank)
	assert(store.claim_hunt("two",{"level":45}))
	assert(store.preference("hunter_xp",0)==5776)
	assert(not gear.refine("unknown"))
	store.storage_error=ERR_FILE_CANT_WRITE
	assert(not gear.refine("sword") and gear.crystals()==65)
	store.storage_error=OK
	for tier in 10:
		var power := gear.power("sword")
		var hit := gear.pve_damage("sword",34)
		assert(gear.refine("sword") and gear.power("sword")>power)
		assert(gear.pve_damage("sword",34)>hit and gear.refinement("knife")==0)
	assert(gear.crystals()==0 and not gear.refine("sword"))
	assert(store.set_preference("hunter_xp",30000))
	assert(store.hunter_level()==20 and store.experience_caption()=="满级")
	assert(Armory.multiplier(2,999)==Armory.multiplier(2,0))
	print("ESTATE_GROWTH_OK")
	quit()
