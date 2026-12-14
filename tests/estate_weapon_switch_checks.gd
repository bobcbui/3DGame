extends SceneTree
## Real session, HUD buttons and file-backed preference. Count only immediate
## refreshes within each press, separately from the periodic map readout.
const Session:=preload("res://games/princess/princess_session.gd")
const Weapon:=Session.Weapon
const SETTING:="estate_weapon"

class Measured extends Session:
	var refreshes:=0

	func _refresh() -> void:
		refreshes+=1
		super._refresh()

var game:=Measured.new()

func _initialize() -> void:
	create_timer(100.,true,false,true).timeout.connect(quit.bind(1))
	run.call_deferred()

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	game.refreshes=0
	game._input(event)

func click(slot:int) -> void:
	var button:Button=game.hud._weapon_buttons[slot]
	game.refreshes=0
	# BaseButton toggles before emitting pressed.
	button.set_pressed_no_signal(not button.button_pressed)
	button.pressed.emit()

func check(slot:int,refreshes:int) -> void:
	assert(game.refreshes==refreshes)
	assert(game.combat.equipped==slot and game.hud.active_slot==slot)
	assert(not game.holstered and game.weapon_hand.get_meta("item_id")==Session.Armory.IDS[slot])
	for i in game.hud._weapon_buttons.size():
		assert(game.hud._weapon_buttons[i].button_pressed==(slot==i))
	for skill in game.hud._skills: assert(skill._weapon==slot)

func stored() -> int:
	return int(Session.Inventory.new(game.profile_path).preference(SETTING,-1))

func run() -> void:
	game.profile_path="user://weapon-switch-%d.json"%OS.get_process_id()
	assert(Session.Profile.write(Session.Profile.defaults(),game.profile_path)==OK)
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 10: await physics_frame
	game._focused=true
	game._sync_lock()
	assert(game._locked)
	key(KEY_F2)
	check(Weapon.STAFF,1)
	assert(stored()==Weapon.STAFF)
	var staff:=game.weapon_hand
	# A redundant write would now fail. Reselecting should just reset the
	# stow delay and keep the current attachment and pressed button.
	game.inventory.storage_error=ERR_FILE_CANT_WRITE
	game.combat.stow_left=.1
	click(Weapon.STAFF)
	check(Weapon.STAFF,0)
	assert(game.weapon_hand==staff and game.combat.stow_left==Session.Combat.STOW_DELAY)
	assert(game.hud.notice.text==Session.Combat.TITLES[Weapon.STAFF])
	game._set_holstered(true)
	key(KEY_F2)
	check(Weapon.STAFF,1)
	assert(game.weapon_hand==staff and game.hud.notice.text==Session.Combat.TITLES[Weapon.STAFF])
	key(KEY_Q)
	check(Weapon.BOW,1)
	assert(game.hud.notice.text.contains("未能保存") and stored()==Weapon.STAFF)
	game.inventory.storage_error=OK
	click(Weapon.BOW)
	check(Weapon.BOW,0)
	assert(stored()==Weapon.BOW)
	game.mounted=true
	click(Weapon.STAFF)
	check(Weapon.BOW,0)
	game.mounted=false
	game._switch_slot(-1)
	game._switch_slot(3)
	assert(stored()==Weapon.BOW)
	game._take_practice("staff")
	assert(game._trial=="staff" and stored()==Weapon.BOW)
	key(KEY_F2)
	check(Weapon.STAFF,0)
	assert(game._trial.is_empty() and stored()==Weapon.STAFF)
	click(Weapon.SWORD)
	check(Weapon.SWORD,1)
	key(KEY_QUOTELEFT)
	check(Weapon.STAFF,1)
	assert(stored()==Weapon.STAFF)
	game.free()
	print("ESTATE_WEAPON_SWITCH_OK keys, buttons, redraw, reselect, failed write, retry, trial")
	quit()
