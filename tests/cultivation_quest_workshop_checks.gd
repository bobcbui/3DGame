extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Inventory := preload("res://scripts/lobby_inventory.gd")
const Scenery := preload("res://games/cultivation/cultivation_quest_scenery.gd")
const Rewards := preload("res://games/cultivation/cultivation_quest_rewards.gd")

var game: Session
var profile_path := "user://quest-workshop-%d.json" % Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("_run")

func _open() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.cosmetic_earned.connect(func(id: String): Profile.Collection.grant(profile_path,id))
	game.character_data = Profile.defaults()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 3: await physics_frame

func pick(caption: String) -> void:
	for btn: Button in game.journal.page_content.find_children("*","Button",true,false):
		if btn.text.begins_with(caption) and not btn.disabled and btn.is_visible_in_tree():
			btn.pressed.emit()
			return
	assert(false,"Missing enabled button "+caption)

func _run() -> void:
	await _open()
	assert(game.landscape.has_node("SnowmeltReflection/LampReflection"))
	assert(game.landscape.has_node("WorkshopGround/HerbalistsWalk"))
	assert(game.landscape.pharmacist.skeleton.has_node("HerbSatchel/DividedBag"))
	game._ground_teleport(Data.Sect.TAILOR,0)
	game._interact()
	pick("试穿采药腰囊")
	pick("换一款滚边")
	var preview = game.journal.page_content.find_children("*","SubViewportContainer",true,false)[0]
	assert(preview.scene.avatar.wardrobe_nodes.backpack.get_meta("item_id")=="herb_mugwort")
	assert(preview.scene.avatar.settings.name==game.character_data.name)
	pick("交付并收下腰囊")
	var p := game.progress
	assert(p.pouch_colors==["herb_mugwort"] and Profile.Collection.owned(profile_path,{}).has("herb_mugwort"))
	game.quest_interactions.take_pouch("herb_lilac")
	assert(p.pouch_colors.size()==1)
	p.adjust("sage",2)
	pick("试穿采药腰囊")
	pick("两份篁叶调制染液")
	assert(p.count("sage")==0 and p.count("herb_dye")==1)
	pick("消耗染液解锁")
	assert(p.count("herb_dye")==0 and p.pouch_colors.size()==2)
	game.journal.close_page()
	p.adjust("blade",1)
	game.journal.open_weapon_forge("blade")
	pick("还差 2 块 · 找强化材料")
	assert(game.journal.active_page=="quest" and game.journal.reward_shortage==2)
	pick("溪畔凝露")
	assert(game.journal.quest_section=="支线")
	var rows := Rewards.matches(p,"找强化材料",Data.Sect.PHARMACIST,4)
	assert(not rows.is_empty())
	for row in rows: assert(row.ore>=4)
	pick("学术法")
	pick("窑门留火")
	assert(game.journal.selected_chapter=="echo_06" and game.journal.active_page=="chapters")
	game.journal.close_page()
	assert("庭院" in Data.Sect.herb_directions(Data.Sect.COURT))
	assert("雪脊" in Data.Sect.herb_directions(Data.Yunling.SITES.yunling_snow.point))
	assert("三枝" in Data.Sect.herb_directions(Data.Sect.SPRING_HERB))
	game._ground_teleport(Data.site("forge").point,0)
	game._interact()
	pick("翻阅《暖炉引息》抄本")
	pick("研读并习得")
	assert(p.learned("hearth_draw"))
	pick("赤砂坊学徒的邀约")
	game._ground_teleport(Scenery.HEARTH+Vector2(2.7,1.7),0)
	game._refresh_hud()
	var apprentice := game.landscape.forge_apprentice
	assert(apprentice.skeleton.has_node("FireTongs/Tongs") and apprentice.skeleton.has_node("ForgeApron/StitchedPocket"))
	assert(game._caption_actor == "kiln_apprentice")
	var plate := apprentice.get_parent().get_node("Nameplate") as CultivationNearbyCaption
	game.landscape.refresh_captions(game.player,game._caption_actor,true,false)
	assert(plate.get_layer_mask_value(1))
	var foe := CultivationNearbyCaption.new()
	foe.combat_only = true
	apprentice.get_parent().add_child(foe)
	game.landscape.refresh_captions(game.player,"",false,false)
	assert(not plate.get_layer_mask_value(1) and not foe.get_layer_mask_value(1))
	game.landscape.refresh_captions(game.player,"",false,true)
	assert(foe.get_layer_mask_value(1))
	foe.free()
	game._interact()
	pick("跳过试法")
	assert(p.learned("hearth_draw") and p.hearth_lesson==Progress.HearthLesson.SKIPPED)
	game._interact()
	pick("接下试炉")
	assert(p.assign("hearth_draw",0))
	game._ground_teleport(Scenery.HEARTH,0)
	game._cast_hotbar_slot(0)
	assert(p.hearth_mask==7 and p.hearth_lesson==Progress.HearthLesson.COMPLETE)
	game._ground_teleport(Data.Sect.PHARMACIST,0)
	game._interact()
	pick("接取并追踪")
	game.journal.close_page()
	game._ground_teleport(Data.Sect.SPRING_HERB+Vector2(1,0),0)
	game._interact()
	game._ground_teleport(Data.Sect.PHARMACIST,0)
	game._interact()
	pick("交付凝露穗")
	assert(game.quest_interactions.rack.find_children("HungSpray*","Node3D",true,false).size()==3)
	game.free()
	await _open()
	assert(game.quest_interactions.rack!=null and game.quest_interactions.kiln_mask==7)
	assert(game.progress.pouch_colors.size()==2 and game.progress.hearth_lesson==Progress.HearthLesson.COMPLETE)
	var record := Profile.Collection.directory(profile_path)
	DirAccess.remove_absolute(record.path_join("herb_mugwort.owned"))
	Inventory.restore_game_rewards(profile_path)
	assert(Profile.Collection.owned(profile_path,{}).has("herb_mugwort"))
	DirAccess.remove_absolute(game.progress.path)
	for id in game.progress.pouch_colors:
		DirAccess.remove_absolute(record.path_join(id+".owned"))
	DirAccess.remove_absolute(record)
	game.free()
	print("QUEST_WORKSHOP_OK reward search, field directions, two shared pouches, three kilns, drying rack, save restoration")
	quit()

