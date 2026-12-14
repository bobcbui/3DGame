extends RefCounted

const Inventory := preload("res://scripts/space_inventory.gd")
const Cosmetics := preload("res://scripts/cosmetic_collection.gd")
const Hand := preload("res://games/princess/estate_hand.gd")
const IDS := ["sword","staff","bow"]
const MELEE := ["sword"]
const SLOTS := [["sword"],["staff"],["bow"]]
const LABELS := ["剑","法杖","弓箭"]
const BLADES := {
	"sword":{"title":"玫瑰长剑","reach":2.8,"interval":.55,"damage":34},
	"staff":{"title":"流萤法杖","reach":26.,"interval":.85,"damage":39},
	"bow":{"title":"湖光长弓","reach":37.,"interval":.65,"damage":30},
}
static func model(id: String, avatar: MorphAvatar = null) -> Node3D:
	match id:
		"staff":
			var staff := preload("res://games/cultivation/assets/models/relic_firefly_staff.glb").instantiate() as Node3D
			# The original staff's binding runs from .194 to .375 along its 1.436 m shaft.
			return Hand.fit_prop(staff, avatar, .67, 1.436, .2845)
		"bow": return Hand.fitted_bow(avatar)
	return preload("res://games/princess/assets/royal_sword.glb").instantiate()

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

static func display_name(id: String) -> String:
	return "流萤法杖" if id==Inventory.CRYSTAL_CARBINE else Inventory.ITEMS[id].title

static func title(id: String) -> String:
	return str(BLADES[id].title) if id in BLADES else ""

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
	# Godot can still query a mesh's material while removing its last
	# override. Let the parent hold the dyes until all child meshes are gone.
	if not paints.is_empty(): model.set_meta("_finish_materials", paints.values())
