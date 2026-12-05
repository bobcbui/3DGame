extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Scenery := preload("res://games/cultivation/cultivation_quest_scenery.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Preview := preload("res://games/cultivation/cultivation_wardrobe_preview.gd")
var game
const Journal := preload("res://games/cultivation/cultivation_hud.gd")
var journal: Journal:
	get: return game.journal
var rack: Node3D
var kilns: Node3D
var kiln_mask := -1
var rhythm: Tween
var heard_segments := 0

func _init(session) -> void:
	game = session

func furnace_art() -> String:
	if game.progress.learned("hearth_draw"):
		return "hearth_draw"
	return "hearth" if game.progress.learned("hearth") else ""

func borrow_primer() -> void:
	if not at(Data.site("forge").point,3.2):
		return
	if game.progress.count(Data.FORGE_PRIMER)==0:
		game.progress.adjust(Data.FORGE_PRIMER,1)
		game._commit()
	game.journal.bag_filter = "manual"
	game.journal.selected_bag_item = Data.FORGE_PRIMER
	game.journal.open_page("bag")

func sync_world() -> void:
	if game.in_trial or not is_instance_valid(game.landscape):
		return
	var p: Progress = game.progress
	if p.spring_herb == Data.Sect.Herb.COMPLETE and not is_instance_valid(rack):
		rack = Scenery.drying_rack(game.landscape)
	if furnace_art().is_empty():
		return
	if not is_instance_valid(game.landscape.forge_apprentice):
		var point := Scenery.HEARTH+Vector2(2.7,1.7)
		game.landscape.forge_apprentice = game.landscape._spawn_actor("kiln_apprentice",point,
			{"name":"炉坊学徒 · 阿陶","outfit_color":"#b87b5e","bangs":1},-2.29,Scenery.View.GOLD)
	if kiln_mask != p.hearth_mask:
		kiln_mask = p.hearth_mask
		if is_instance_valid(kilns):
			game._remove_view(kilns)
		kilns = Scenery.stoves(game.landscape,kiln_mask)

func at(point: Vector2, radius: float) -> bool:
	return not game.in_trial and game.ferry_side==0 and game._near(point,radius) and absf(game.player.position.y-game.landscape.road_height_at(point.x,point.y)) < 1.8

func hearing() -> bool:
	return game.progress.bell_witness and game.progress.chapter_book.tracked == "echo_01" and game.progress.chapter_book.matches("visit","way_start")

func hear_testimony() -> void:
	if not game.progress.chapter_book.matches("visit","way_start") or game.progress.chapter_book.tracked != "echo_01":
		return
	game.progress.bell_witness = true
	game._commit()
	journal.show_dialogue("渡人 · 温澄","西岸那晚响的是长、短、长。你去我身后那口旧钟边，听听东西两岸各是什么节奏。")

func open_bell(message := "") -> void:
	if not hearing() or not at(Scenery.BELL,2.0):
		return
	journal.show_dialogue("渡口旧钟",message + "温澄记得的急汛号是长、短、长。听两岸的钟，找出当夜的求援声。",[
		{"label":"听第一段","action":play_bell.bind(false)},{"label":"听第二段","action":play_bell.bind(true)},
		{"label":"选第一段","action":answer_bell.bind(false)},{"label":"选第二段","action":answer_bell.bind(true)}])

func play_bell(west: bool) -> void:
	if not hearing() or not at(Scenery.BELL,2.0):
		return
	if rhythm and rhythm.is_valid():
		rhythm.kill()
	var line := game.journal.page_content.find_child("DialogueText",true,false) as Label
	line.text = "第二段　" if west else "第一段　"
	rhythm = line.create_tween()
	for long_note: bool in ([true,false,true] if west else [false,true,false]):
		rhythm.tween_callback(_ring.bind(line,long_note))
		rhythm.tween_interval(.87 if long_note else .42)
	rhythm.tween_callback(func(): heard_segments |= 2 if west else 1)

func _ring(line: Label, long_note: bool) -> void:
	if line.is_visible_in_tree() and game.journal.active_page == "dialogue":
		line.text += " ━━━ " if long_note else " ▪ "
		game.sounds.play_cue("old_bell_long" if long_note else "old_bell_short")

func answer_bell(west: bool) -> void:
	if not hearing() or not at(Scenery.BELL,2.0):
		return
	if heard_segments != 3:
		open_bell("两岸都听完，再帮温澄辨认。\n")
		return
	if not west:
		open_bell("这一段头尾都短。再听一遍。\n")
		return
	game._record_chapter_event("visit","way_start")

func beacon(step: Dictionary) -> bool:
	return game.progress.chapter_book.tracked=="echo_02" and step.get("event")=="seal" and step.site=="way_beacon"

func interact_lamp() -> void:
	var step: Dictionary = game.progress.chapter_book.current()
	if not beacon(step) or not at(game._chapter_point(step),1.82):
		return
	match game.progress.chapter_book.step_count("echo_02"):
		0:
			if game.progress.lamp_turn==2:
				game._record_chapter_event("seal","way_beacon")
				game.journal.notify("星标已校准，绕到对岸观察水影")
				return
			game.progress.lamp_turn += 1
			game._commit()
			game.journal.notify("星标亮了，按 F 确认" if game.progress.lamp_turn==2 else "光束移向石标左侧，再按 F 转一格")
		1:
			game._record_chapter_event("seal","way_beacon")
			journal.show_dialogue("对岸的水影","台灯在头顶是青白的一点，水面却把它拉成了长线。试着从雪路口辨一辨。")
		2:
			journal.show_dialogue("雪线辨灯","哪一道光，会让谷底的行人误以为关门还开着？",[
				{"label":"石台上的暖火","action":choose_lamp.bind(false)},
				{"label":"水面拉长的青光","action":choose_lamp.bind(true)}])

func choose_lamp(correct: bool) -> void:
	var step: Dictionary = game.progress.chapter_book.current()
	if not beacon(step) or game.progress.chapter_book.step_count("echo_02")!=2 or not at(game._chapter_point(step),1.82):
		return
	if not correct:
		game.journal.notify("暖火有固定的灯座。再看水面那条青白长线。")
		return
	game.journal.close_page()
	game._record_chapter_event("seal","way_beacon")

func hearth_prompt() -> String:
	if furnace_art().is_empty() or not at(Scenery.HEARTH,5.5):
		return ""
	if at(Scenery.HEARTH+Vector2(2.7,1.7),1.75):
		return "与炉坊学徒阿陶交谈"
	if game.progress.hearth_lesson == Progress.HearthLesson.ACTIVE and at(Scenery.HEARTH,1.85):
		return "在三炉中央试法"
	return ""

func visit_hearth() -> void:
	if furnace_art().is_empty() or game._wait_for_travel():
		return
	game._travel("forge")

func hearth_dialogue() -> void:
	var p: Progress = game.progress
	if furnace_art().is_empty() or game.in_trial:
		return
	var actions: Array[Dictionary] = []
	var words := "你已经学会了%s。来试炉场中央施一次法，看看火能传多远。" % Data.SKILLS[furnace_art()].name
	if p.hearth_lesson == Progress.HearthLesson.COMPLETE:
		words = "三炉都暖透了。下次站在阵心，你就知道能护住哪一圈人。"
	else:
		if p.hearth_lesson != Progress.HearthLesson.ACTIVE:
			actions.append({"label":"接下试炉","action":set_hearth.bind(true)})
		elif at(Scenery.HEARTH,1.85):
			actions.append({"label":"施展"+str(Data.SKILLS[furnace_art()].name),"action":cast_hearth})
		else:
			words = "去三座炭炉的中央，可按 F 试放，也可用已经装配的快捷键。"
		actions.append({"label":"跳过试法","action":set_hearth.bind(false)})
	journal.show_dialogue("炉坊学徒 · 阿陶",words,actions)

func set_hearth(active: bool) -> void:
	if furnace_art().is_empty() or game.progress.hearth_lesson == Progress.HearthLesson.COMPLETE:
		return
	game.progress.hearth_lesson = Progress.HearthLesson.ACTIVE if active else Progress.HearthLesson.SKIPPED
	game.journal.close_page()
	game._commit()
	game.journal.notify("到赤砂坊学徒身边的三炉中央试法" if active else "已跳过试炉，已学的术法可正常使用")

func cast_hearth(skill := "") -> void:
	if not can_practice_hearth():
		return
	game.journal.close_page()
	# Environmental practice uses the learned effect without borrowing a loadout.
	if skill.is_empty():
		skill = furnace_art()
	if skill not in ["hearth","hearth_draw"] or not game.progress.learned(skill):
		return
	var art: Dictionary = Data.SKILLS[skill]
	game._play_combat_pose("cast",game.player.position,Vector3.INF)
	game._impact(game.player.position,art.get("radius",art.get("reach",2.0)),art.color)
	game.sounds.play_art(art)
	warm_stoves(skill)

func can_practice_hearth() -> bool:
	return not furnace_art().is_empty() and game.progress.hearth_lesson == Progress.HearthLesson.ACTIVE and at(Scenery.HEARTH,3.5)

func warm_stoves(skill: String) -> void:
	if not can_practice_hearth():
		return
	var origin: Vector2 = game._location()
	var art: Dictionary = Data.SKILLS[skill]
	var radius := float(art.get("radius",art.get("reach",2.0)))
	var mask: int = game.progress.hearth_mask
	for i in Scenery.STOVES.size():
		var stove: Vector2 = Scenery.HEARTH+Scenery.STOVES[i]
		if origin.distance_to(stove) <= radius and not (game.progress.hearth_mask & (1<<i)):
			var mouth := Vector3(stove.x,game.landscape.road_height_at(stove.x,stove.y)+.55,stove.y)
			preload("res://games/cultivation/cultivation_spell_vfx.gd").flight(game.current_map,game.player.position+Vector3.UP*1.1,mouth,.085,art.color,"arc")
			game.progress.hearth_mask |= 1<<i
	if mask == game.progress.hearth_mask:
		return
	if game.progress.hearth_mask == 7:
		game.progress.hearth_lesson = Progress.HearthLesson.COMPLETE
		game.journal.notify("三炉齐暖 · 阿陶记下了你施术的范围")
	else:
		game.journal.notify("近处的炉火已燃，到三炉中央再试一次")
	game._commit()

func pouch_preview(id: String) -> void:
	if id not in Data.Sect.POUCHES or not at(Data.Sect.TAILOR,2.5):
		return
	var p: Progress = game.progress
	var other: String = Data.Sect.POUCHES[1-Data.Sect.POUCHES.find(id)]
	var actions: Array[Dictionary] = [{"label":"换一款滚边","action":pouch_preview.bind(other)}]
	var words := "腰侧留了一个放药剪的扣子。拖动角色可以查看侧面。"
	if id not in p.pouch_colors:
		if p.pouch_colors.is_empty() or p.count("herb_dye")>0:
			actions.append({"label":"交付并收下腰囊" if p.pouch_colors.is_empty() else "消耗染液解锁","action":take_pouch.bind(id)})
		elif p.count("sage")>=2:
			actions.append({"label":"两份篁叶调制染液","action":mix_dye.bind(id)})
		else:
			words += " 第二色需要一瓶草木染液，带两份青篁村的篁叶来，我替你调。"
	else:
		words += " 这款已经收入大厅背包。"
	journal.show_dialogue("绮罗 · "+str(Profile.Wardrobe.item("backpack",id)[1]),words,actions)
	var j = game.journal
	j.modal_extent = Vector2(716,520)
	j._refresh_modal_layout()
	j.page_content.get_child(1).hide()
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 262
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	j.page_content.add_child(row)
	j.page_content.move_child(row,1)
	var preview := Preview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(preview)
	var portrait := TextureRect.new()
	portrait.texture = load("res://assets/terrace/wardrobe/%s.webp"%id)
	portrait.custom_minimum_size.x = 155
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var avatar: Dictionary = Profile.validate(game.character_data)
	avatar.wardrobe["backpack"] = id
	preview.present(avatar,p.wardrobe_outfit(),"",p.wardrobe_muted)
	preview.focus_part("waist",false)
	preview.turn(-.55)

func take_pouch(id: String) -> void:
	var p: Progress = game.progress
	if not at(Data.Sect.TAILOR,2.5) or id not in Data.Sect.POUCHES or id in p.pouch_colors:
		return
	if not p.pouch_colors.is_empty():
		if p.count("herb_dye")<1:
			return
		p.adjust("herb_dye",-1)
	p.pouch_colors.append(id)
	game._commit()
	if not game.profile_path.is_empty() and not game._journey_write_pending:
		game.cosmetic_earned.emit(id)
	game._talk_to_tailor()
	game.journal.notify("已收下"+str(Profile.Wardrobe.item("backpack",id)[1])+" · 大厅背包可穿戴")

func mix_dye(id: String) -> void:
	var p: Progress = game.progress
	if not at(Data.Sect.TAILOR,2.5) or p.pouch_colors.size()!=1 or id in p.pouch_colors or p.count("sage")<2 or p.count("herb_dye")>0:
		return
	p.adjust("sage",-2)
	p.adjust("herb_dye",1)
	game._commit()
	pouch_preview(id)

