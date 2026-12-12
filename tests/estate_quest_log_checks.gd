extends SceneTree

const Jobs := preload("res://games/princess/estate_quest_log.gd")
const Store := Jobs.Store

func _initialize() -> void:
	var store:=Store.new()
	var journal:=Jobs.Journal.new()
	assert(not Jobs.claim("feed",store,journal) and not Jobs.claim("typo",store,journal))
	journal.fed=true
	assert(Jobs.hint(store,journal).contains("领取"))
	assert(store.set_preference("tracking","feed"))
	store.storage_error=ERR_FILE_CANT_WRITE
	assert(not Jobs.claim("feed",store,journal) and not Jobs.paid("feed",store))
	store.storage_error=OK
	assert(Jobs.claim("feed",store,journal))
	assert(not Jobs.claim("feed",store,journal) and store.preference("tracking","")=="")
	assert(store.preference("hunter_xp",0)==120 and store.preference("practice_credits",0)==5)
	journal.ridden=true
	journal.targets=7
	journal.camps={"0":true,"1":true,"2":true,"3":true}
	journal.displayed=true
	store.data.settings.merge({"hunt_count":25,"boss_count":1,"white_crag_track":3,
		"town_contacts":{"a":true,"b":true,"c":true},"addresses_visited":{"a":true,"b":true},
		"residents_met":{"a":true,"b":true,"c":true,"d":true}})
	for id: String in Jobs.JOBS:
		if id!="feed": assert(Jobs.claim(id,store,journal),id)
	assert(store.hunter_level()==20 and store.preference("hunter_xp",0)==Store.xp_for(20))
	assert(Jobs.hint(store,journal).contains("副本"))
	print("ESTATE_QUEST_LOG_OK ",Jobs.JOBS.size())
	quit()
