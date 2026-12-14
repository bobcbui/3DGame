extends "res://games/princess/estate_fauna_move.gd"
## One authoritative countdown drives the pose, its warning and the
## visible strike. A visitor may predict the effect, never the damage.
const RECOVERY:=1.76
var pose:RefCounted
var _serial_key:String
var count:=0
var _received:=0
var _armed:=false
var _vault:=false

func cast(from:Vector3,aim:Vector3,rage:bool,alternate:bool,vault:bool) -> void:
	super.cast(from,aim,rage,alternate,vault)
	_vault=vault
	_armed=true

func step(actor,hero:Vector3,alert:bool,delta:float) -> int:
	var damage:=super.step(actor,hero,alert,delta)
	if not alert and _armed: _cancel()
	return damage

func follow(actor,delta:float) -> void:
	actor.recovery=maxf(0.,actor.recovery-delta)

func _in_flight(_progress:float) -> void:
	pass

func _contact() -> Node3D:
	return null

func _cancel() -> void:
	_armed=false
	pose.cancel()
	hide()

func animate(actor,delta:float,speed:float,up:Vector3) -> void:
	var strike:bool=_armed and actor.warmup<=0.
	if strike:
		_armed=false
		count+=1
		pose.landed()
		if actor.recovery<=0.: actor.recovery=RECOVERY
	pose.pose(delta,actor.phase,speed,actor.warmup,windup,up,actor.recovery>.58 and speed>.3)
	if strike:
		var impact:=_contact()
		if impact: actor.ground_strike.emit(impact)
	elif _armed:
		_in_flight(1.-actor.warmup/windup)

func snapshot(actor,extra:Dictionary) -> void:
	extra[_serial_key]=count
	extra.recovery=actor.recovery
	if count>0 and actor.recovery>RECOVERY-.55:
		extra.landing=[origin,target]
		# The turtle can alternate between a disc and a ring at the
		# same range. A peer that missed the warning needs that choice.
		if move==M.RING: extra.surge=surge

func stale(extra:Dictionary) -> bool:
	# Several packets can arrive before animate() displays the landing.
	return extra.has(_serial_key) and int(extra[_serial_key])<maxi(count,_received)

func receive(actor,extra:Dictionary,fresh:bool) -> void:
	var serial:=int(extra.get(_serial_key,count))
	_received=serial
	if fresh:
		count=serial
		_armed=actor.warmup>0.
	actor.recovery=float(extra.get("recovery",0.))
	if not fresh and serial>count and actor.warmup<=0.:
		var pair:Array=extra.get("landing",[])
		var alternate:=bool(extra.get("surge",false))
		if pair.size()==2 and (not _armed or origin!=pair[0] or target!=pair[1] or (move==M.RING and surge!=alternate)):
			cast(pair[0],pair[1],false,alternate,actor.in_vault)
			hide()
		# Consume a repeated confirmation only once, in animate().
		count=serial-int(_armed)
	elif actor.warmup<=0. and _armed and actor.recovery<=0. and extra.has(_serial_key):
		_cancel()
