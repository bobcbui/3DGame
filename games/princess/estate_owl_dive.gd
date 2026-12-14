extends "res://games/princess/estate_charge_cast.gd"
const Owl:=preload("res://games/princess/estate_owl_pose.gd")
const Claw:=preload("res://games/princess/estate_moon_claw.gd")
const BRAKE:=1.06

func _init(visual:Node3D) -> void:
	brake=BRAKE
	pose=Owl.new(visual)
	_serial_key="dives"

func _recover(actor,desired:Vector3) -> Vector3:
	if actor.recovery>.58:
		# Gain separation before turning back. Do not freeze when a short
		# dive ends inside the ordinary approach's stand-off distance.
		var away:Vector3=(actor.position-target).slide(Vector3.UP).normalized()
		if away.is_zero_approx(): away=-_heading
		var bank:=smoothstep(.58,.87,actor.recovery)*smoothstep(PLANT,.31,RECOVERY-actor.recovery)
		return desired.lerp(away.rotated(Vector3.UP,-1.09)*actor.walk_speed,bank)
	return desired

func _contact() -> Node3D:
	return Claw.play(self,pose.claws(),target,_heading,_vault)
