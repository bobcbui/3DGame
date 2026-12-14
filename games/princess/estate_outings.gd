extends "res://games/princess/estate_activity.gd"

const PAGES:={"pastimes":"庄园活动","routes":"庄园路线册","album":"野生动物摄影手记","courier":"管家的托运单","riding":"栗子的马术课","fishing":"湖畔渔获手册","bells":"钟声接力","runeguide":"古岩巨像 · 双符石"}
const PROMPTS:={"cargo_load":"F  装载托运货物","cargo_drop":"F  交付货物","steward":"F  与管家安德交谈","school":"F  马术练习","fish_bank":"F  选择钓位与鱼群","aquarium":"F  查看客厅鱼缸","study_frame":"F  查看书房照片","bell_stand":"F  钟声接力","rune":"F  激活符石","rod":"F  收起钓竿"}
var courses:=preload("res://games/princess/estate_courses.gd").new()
var photos:=preload("res://games/princess/estate_observations.gd").new()
var cargo:=preload("res://games/princess/estate_commissions.gd").new()
var school:=preload("res://games/princess/estate_riding_school.gd").new()
var fish:=preload("res://games/princess/estate_angling.gd").new()
var bells:=preload("res://games/princess/estate_bell_trial.gd").new()
var runes:=preload("res://games/princess/estate_runestones.gd").new()
var ready:=false
var mode:=-1

func setup(session) -> void:
	super.setup(session)
	for activity in [courses,photos,cargo,school,fish,bells,runes]: activity.setup(session)
	ready=true

func update_room() -> void:
	if not ready or mode==game.room.mode: return
	var prior:=mode
	mode=game.room.mode
	var local_world:=host_world()
	if prior in [Net.Mode.SOLO,Net.Mode.HOST] and local_world:
		for id: String in courses.runs.keys():
			if id!=local_id(): courses.cancel(id)
		for id in bells.state.get("team",[]):
			if id!=local_id(): bells.leave(id)
	else:
		put_away()
		courses.restore()
		bells.render({})
		runes.reset()
		if local_world:
			photos.show_frame(game.inventory.preference("study_photo",{}))
			fish.display(game.inventory.preference("aquarium_fish",{}))
		else:
			courses.book={"routes":{},"records":{}}
			photos.show_frame({})
			fish.display({})
	if mode==Net.Mode.HOST:
		share("course_book",courses.book)
		courses.broadcast()
		share("frame",photos.hanging)
		share("aquarium",fish.shown)
		share("bells",bells.state)
		share("runes",runes.state)
		if game.activities.hunt_started: game.activities._share_hunt(game)

func receive(kind: String,values: Dictionary,actor: String,p: Vector2,mount: int) -> void:
	if not ready: return
	if kind.begins_with("bell_"):
		bells.command(kind,values,actor,p)
		return
	match kind:
		"course_start": courses.start(values,actor,p,mount)
		"course_cancel": courses.cancel(actor)
		"rune_activate": runes.command(values,actor,p,mount)

func snapshot(kind: String,values: Dictionary) -> void:
	if not ready: return
	match kind:
		"course_book":
			courses.book=values.duplicate(true)
			refresh("routes")
		"course_runs": courses.receive_runs(values)
		"frame":
			photos.show_frame(values)
			refresh("album")
		"aquarium":
			fish.display(values)
			refresh("fishing")
		"bells": bells.render(values)
		"runes": runes.render(values)

func step(delta: float) -> void:
	if not ready: return
	courses.step()
	cargo.step(delta)
	school.step(delta)
	fish.step(delta)
	bells.step()
	runes.step(delta)

func tool_active() -> bool:
	return photos.viewing or fish.active()

func put_away() -> void:
	if photos.viewing: photos.toggle()
	if fish.active(): fish.stop()

func interaction() -> String:
	if not ready: return ""
	var p:=here()
	if fish.active(): return "rod"
	if ride()==0 and runes.near_index(p)>=0: return "rune"
	if not cargo.order.is_empty():
		if cargo.order.stage=="loaded" and p.distance_to(cargo.destination())<7.5 and ride()==(1 if cargo.order.kind=="flowers" else 2): return "cargo_drop"
		if cargo.order.stage=="pickup" and p.distance_to(cargo.pickup())<5 and (ride()==1 if cargo.order.kind=="flowers" else ride()!=1): return "cargo_load"
	if ride()!=0: return ""
	if game.indoors:
		if game.player.position.y-game.estate.castle_height>2.0: return ""
		if p.distance_to(fish.TANK)<2.1: return "aquarium"
		if p.distance_to(photos.FRAME_SITE)<2.1: return "study_frame"
		return ""
	if p.distance_to(cargo.STEWARD)<2.3: return "steward"
	if p.distance_to(school.SCHOOL)<2.5: return "school"
	if p.distance_to(bells.SITE)<2.6: return "bell_stand"
	if fish.bank()>=0: return "fish_bank"
	return ""

func interact(id: String) -> bool:
	match id:
		"rune": runes.activate()
		"cargo_load": cargo.load_cargo()
		"cargo_drop": cargo.deliver()
		"rod": fish.stop()
		"steward": game._show("courier")
		"school": game._show("riding")
		"aquarium","fish_bank": game._show("fishing")
		"study_frame": game._show("album")
		"bell_stand": game._show("bells")
		_: return false
	return true

func status() -> String:
	if not ready: return ""
	for activity in [fish,photos,runes,courses,bells,school,cargo]:
		var line:String=activity.status()
		if not line.is_empty(): return line
	return ""

func panel(page: String) -> void:
	if page == "pastimes" and game.indoors and game.hud.on_castle_island:
		World.Courtyard.guide(game)
		return
	game.hud._page_title.text=PAGES[page]
	if page=="pastimes":
		for key: String in PAGES:
			if key!=page: action(PAGES[key],game._show.bind(key))
		return
	match page:
		"routes": courses.panel()
		"album": photos.panel()
		"courier": cargo.panel()
		"riding": school.panel()
		"fishing": fish.panel()
		"bells": bells.panel()
		"runeguide":
			paragraph("古岩巨像在半血时举盾。到西侧符石按 F，再在 24 秒内到东侧符石按 F。两块符石共鸣后，巨像会倒伏 3 秒，趁机反击。队友可以提前在两侧就位。")
			paragraph("击中首领或亲手激活符石都计入讨伐收获，在旅程手记中查看贡献与战利品。")
			action("标记古岩营地",navigate.bind(World.Geo.CAMPS[3],"古岩营地"))
	action("返回庄园活动",game._show.bind("pastimes"))
