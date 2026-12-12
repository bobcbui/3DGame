extends RefCounted

const Guns := preload("res://games/shooter/shooter_arsenal.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Cosmetics := preload("res://scripts/cosmetic_collection.gd")
const PRIMARY := ["carbine","ak","m421","sniper","machine_gun","rotary","crystal_carbine"]
const SIDEARMS := ["auto_pistol","revolver"]
const MELEE := ["sword","knife","machete","greatsword"]
const SLOTS := [PRIMARY,SIDEARMS,MELEE]
const LABELS := ["主武器","副武器","近战"]
const FIELD_DAMAGE := {"carbine":24,"ak":32,"m421":21,"sniper":62,"machine_gun":18,"rotary":14,"crystal_carbine":27,"auto_pistol":15,"revolver":39}
const REACH := {"carbine":37.0,"ak":43.0,"m421":40.0,"sniper":96.0,"machine_gun":42.0,"rotary":34.0,"crystal_carbine":37.0,"auto_pistol":21.0,"revolver":29.0}
const BLADES := {
	"sword":{"title":"玫瑰长剑","reach":2.72,"interval":.53,"damage":34},
	"knife":{"title":"小刀","reach":1.65,"interval":.27,"damage":19},
	"machete":{"title":"大砍刀","reach":2.38,"interval":.65,"damage":43},
	"greatsword":{"title":"巨剑","reach":3.48,"interval":.93,"damage":60},
}
const FINISHES := {
	"original":["原装","",Color.WHITE],
	"lake":["湖青","",Color("39b9a8")],
	"rally":["赛道夕照","weapon_skin_rally",Color("fa754d"),["mint_jacket"]],
	"dusk":["暮紫守望","weapon_skin_ruins",Color("9873db"),["violet_pack"]],
	"gold":["远行琥珀","weapon_skin_runner",Color("deb454"),["amber_shoes","ink_shoes"]],
}
const MAX_LEVEL := 5
var inventory: Inventory

func _init(store: Inventory) -> void:
	inventory=store

static func slot_for(id: String) -> int:
	for slot in SLOTS.size():
		if id in SLOTS[slot]: return slot
	return -1

static func title(id: String) -> String:
	return str(BLADES[id].title if id in BLADES else Guns.PROFILES[id].title)

func selection(slot: int) -> String:
	var id: String = str(inventory.preference("gear_slot_%d" % slot,SLOTS[slot][0]))
	return id if id in SLOTS[slot] else str(SLOTS[slot][0])

func choose(id: String) -> bool:
	var slot:=slot_for(id)
	return slot>=0 and (selection(slot)==id or inventory.set_preference("gear_slot_%d"%slot,id))

func level(id: String) -> int:
	return clampi(int(inventory.preference("gear_level_"+id,1)),1,MAX_LEVEL)

func credits() -> int:
	return maxi(0,int(inventory.preference("practice_credits",4)))

func train() -> void:
	inventory.set_preference("practice_credits",mini(99999,credits()+1))

func upgrade(id: String) -> bool:
	if slot_for(id)<0: return false
	var current:=level(id)
	if current>=MAX_LEVEL or credits()<current*2: return false
	var next:=inventory.snapshot()
	next.settings["practice_credits"]=credits()-current*2
	next.settings["gear_level_"+id]=current+1
	return inventory.commit(next)==OK

static func boosted(base: int, rank: int) -> int:
	return roundi(base*(1.0+.10*(clampi(rank,1,MAX_LEVEL)-1)))

const MAX_REFINEMENT := 10

func refinement(id: String) -> int:
	if inventory.hunter_level() < Inventory.LEVEL_CAP: return 0
	return clampi(int(inventory.preference("refinement_"+id,0)),0,MAX_REFINEMENT)

func crystals() -> int:
	return maxi(0,int(inventory.preference("star_crystals",0)))

func refine_cost(id: String) -> int:
	return 2 + refinement(id)

func refine(id: String) -> bool:
	if slot_for(id)<0 or inventory.hunter_level()<Inventory.LEVEL_CAP: return false
	var cost := refine_cost(id)
	if refinement(id)>=MAX_REFINEMENT or crystals()<cost: return false
	var next := inventory.snapshot()
	next.settings.star_crystals = crystals()-cost
	next.settings["refinement_"+id] = refinement(id)+1
	return inventory.commit(next)==OK

static func multiplier(rank: int, bonus: int) -> float:
	var hero := clampi(rank,1,Inventory.LEVEL_CAP)
	var stars := clampi(bonus,0,MAX_REFINEMENT) if hero==Inventory.LEVEL_CAP else 0
	return (1.0+.03*(hero-1))*(1.0+.12*stars)

func power(id: String) -> int:
	# Compare progression independently of attack cadence.
	return roundi(boosted(100,level(id))*multiplier(inventory.hunter_level(),refinement(id)))

func pve_damage(id: String, trained: int) -> int:
	return roundi(trained*multiplier(inventory.hunter_level(),refinement(id)))

func finish(id: String) -> String:
	var key:=str(inventory.preference("gear_finish_"+id,"original"))
	return key if FINISHES.has(key) else "original"

func owns_finish(key: String) -> bool:
	if not FINISHES.has(key): return false
	var reward: String=FINISHES[key][1]
	if reward.is_empty(): return true
	var owned:=Cosmetics.owned(inventory.character_path,{})
	if owned.has(reward): return true
	var legacy_rewards: Array=FINISHES[key][3] if FINISHES[key].size()>3 else []
	for legacy: String in legacy_rewards:
		if owned.has(legacy): return true
	return false

func paint(id: String,key: String) -> bool:
	return slot_for(id)>=0 and owns_finish(key) and inventory.set_preference("gear_finish_"+id,key)

static func apply_finish(model: Node3D,key: String) -> void:
	if key=="original" or not FINISHES.has(key): return
	var color: Color=FINISHES[key][2]
	var paints: Dictionary={}
	for piece: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if piece.mesh==null or piece.name=="MuzzleFlash": continue
		for i in piece.mesh.get_surface_count():
			var base:=piece.get_active_material(i) as StandardMaterial3D
			if not base or base.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or base.emission_enabled: continue
			if not paints.has(base):
				var coat:=base.duplicate() as StandardMaterial3D
				coat.albedo_color=base.albedo_color.lerp(color,.46 if base.metallic>.5 else .66)
				paints[base]=coat
			piece.set_surface_override_material(i,paints[base])
