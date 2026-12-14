extends "res://games/princess/estate_animated_cast.gd"
## One fixed route for a committed approach, even if the player sidesteps.
## Only MovePattern.step tests the marked ground and applies damage.
const PLANT:=.075
var brake:float
var _heading:=Vector3.BACK
var _step_time:=1./60.

func cast(from:Vector3,aim:Vector3,rage:bool,alternate:bool,vault:bool) -> void:
	super.cast(from,aim,rage,alternate,vault)
	_heading=(aim-from).slide(Vector3.UP).normalized()
	if _heading.is_zero_approx(): _heading=get_parent().basis.z

func step(actor,hero:Vector3,alert:bool,delta:float) -> int:
	_step_time=maxf(.001,delta)
	return super.step(actor,hero,alert,delta)

func locked(actor) -> bool:
	return actor.warmup>0. or actor.recovery>=RECOVERY-PLANT

func facing() -> float:
	return atan2(_heading.x,_heading.z)

func _course(left:float) -> Vector3:
	var length:=(target-origin).slide(Vector3.UP).length()
	var travel:=smoothstep(0.,windup*.57,windup*.57-left)
	return origin+_heading*maxf(0.,length-brake)*travel

func motion(actor,desired:Vector3) -> Vector3:
	if actor.warmup>0.:
		var delta:=(_course(actor.warmup)-Vector3(actor.position)).slide(Vector3.UP)
		return (delta/_step_time).limit_length(23.)
	if actor.recovery>RECOVERY-PLANT: return Vector3.ZERO
	return _recover(actor,desired)

func _recover(actor,desired:Vector3) -> Vector3:
	return Vector3.ZERO if actor.recovery>.58 else desired

func follow(actor,delta:float) -> void:
	super.follow(actor,delta)
	if not _armed: return
	var p:=_course(actor.warmup)
	if actor.warmup>windup*.57: return
	# Follow only the short committed arc. Interpolation between .12 s
	# packets would leave the attacker several metres behind the contact.
	actor.position.x=p.x
	actor.position.z=p.z
	actor.position.y=origin.y if _vault else Geo.floor_at(Vector2(p.x,p.z))
	actor.rotation.y=facing()
	if actor.warmup<=0.:
		# Never interpolate back to the last charge packet. Hold the
		# landing until the host supplies the start of the recovery.
		actor.echo_position=actor.position
		actor.echo_heading=actor.rotation.y
		actor.echo_speed=0.
		actor._echo_left=0.
