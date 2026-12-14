extends RefCounted
## The same attack clock drives the warning and the instant the player
## commits to a dodge. A ring touching the character is not itself a hit.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Gust:=preload("res://games/princess/estate_evade_fx.gd")
const LEAD:=.56
const PRECISE:=.18
const REFUND:=15.
const DURATION:=.27
const ECHO_GRACE:=.12
var _incoming:Dictionary[int,float]={}
var _late:=0.
var origin:=Vector3.INF
var rewarded:=false

static func tiger_reach(relative:Vector3,direction:Vector3) -> float:
	var ahead:=relative.dot(direction)
	var side2:=relative.slide(direction).length_squared()
	var radius2:=Beast.POUNCE_RADIUS*Beast.POUNCE_RADIUS
	if ahead<=-Beast.POUNCE_REAR or side2>=radius2: return INF
	return maxf(0.,ahead-sqrt(radius2-side2))

static func remaining(unit:Beast,at:Vector3) -> float:
	var center:=unit.echo_position if unit.echo_position.is_finite() else unit.position
	if unit.kind==Beast.TIGER:
		var warning:=unit.tiger_move==Beast.TigerMove.WARN
		if not warning and (unit.tiger_move!=Beast.TigerMove.POUNCE or unit.struck): return INF
		if unit.tiger_speed<=0.: return INF
		var distance:=tiger_reach((at-center).slide(Vector3.UP),unit.tiger_dir)
		var travel:=distance/unit.tiger_speed
		if travel>(Beast.POUNCE_SECONDS if warning else unit.tiger_time): return INF
		return travel+(unit.tiger_time if warning else 0.)
	if unit.warmup<=0.: return INF
	if unit.attack: return unit.warmup if unit.attack.covers(at) else INF
	var radius:=unit.attack_range+Beast.REACH_MARGIN
	return unit.warmup if at.distance_squared_to(center)<radius*radius else INF

static func local_threat(unit:Beast,vault:bool,local_id:String) -> bool:
	return is_instance_valid(unit) and unit.health>0 and unit.in_vault==vault \
		and (unit.warmup>0. or unit.kind==Beast.TIGER) and not unit.is_queued_for_deletion() \
		and (unit.prey.is_empty() or unit.prey==local_id) and unit.is_visible_in_tree()

func reset() -> void:
	origin=Vector3.INF
	rewarded=false
	_late=0.
	_incoming.clear()

func begin(game) -> void:
	origin=game.player.position
	var vault:bool=game.dungeons.active()
	var local_id:String=game.inventory.player_id()
	for unit:Beast in game._wildlings:
		if not local_threat(unit,vault,local_id): continue
		var left:=remaining(unit,origin)
		if left>DURATION: continue
		_incoming[unit.get_instance_id()]=left
		if unit.echo_position.is_finite(): _late=ECHO_GRACE

# A late host confirmation may consume a strike already inside this dodge.
# Never extend invulnerability itself, or accept a second hit from that ID.
func after_motion(delta:float) -> void:
	_late-=delta
	if _late<=0. or _incoming.is_empty(): reset()

func awaiting_echo(unit:Beast) -> bool:
	return _late>0. and is_instance_valid(unit) and unit.echo_position.is_finite() \
		and _incoming.has(unit.get_instance_id())

func crossed_origin(unit:Beast,previous:Vector3) -> bool:
	if not _incoming.has(unit.get_instance_id()): return false
	var delta:=(origin-previous).slide(Vector3.UP)
	var reach:=tiger_reach(delta,unit.tiger_dir)
	return reach<=(unit.position-previous).dot(unit.tiger_dir)

func resolve(game,unit:Beast,blocked:bool) -> bool:
	if not is_instance_valid(unit) or not origin.is_finite(): return false
	var id:=unit.get_instance_id()
	var left:float=_incoming.get(id,INF)
	_incoming.erase(id)
	if not blocked and not is_finite(left): return false
	if left>PRECISE or rewarded:
		game.cues.evaded()
		return true
	# Credit only a live strike that actually resolved. Cancellation,
	# attacking another player and multiple hits cannot multiply the refund.
	rewarded=true
	var combat=game.combat
	var before:float=combat.endurance
	combat.endurance=minf(before+REFUND,100.)
	game.cues.perfect_evade(roundi(combat.endurance-before))
	Gust.play(game,combat.motion)
	game.combat_audio.play(&"perfect")
	return true
