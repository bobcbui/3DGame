extends SceneTree
## Sample the fitted face at different offsets within the NPC animation tick.
const Rig := preload("res://engine/character/hybrid_rig.gd")
const PHASES := 120

func _initialize() -> void:
	create_timer(20.0, true, false, true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var actor := Rig.new()
	root.add_child(actor)
	for style in 3:
		var profile := Rig.Profile.defaults("male" if style == 2 else "female")
		profile.outfit_base = mini(style, 1)
		profile.eyelid_open = [82.0, 50.0, 18.0][style]
		actor.build(profile)
		var face := actor.expression_face
		var blink := face.find_blend_shape_by_name(&"Blink")
		var wide := face.find_blend_shape_by_name(&"EyesWide")
		assert(blink >= 0 and wide >= 0)
		var rest := Vector2(face.get_blend_shape_value(blink), face.get_blend_shape_value(wide))
		for hz: int in [60, 12, 10]:
			var delta := 1.0 / hz
			for offset in PHASES:
				actor._next_blink = delta * (offset + 0.5) / PHASES
				var peaks := 0
				for frame in ceili(0.24 * hz) + 1:
					actor._advance_blink(delta)
					if hz == 60:
						# Keep the original high-frequency close, hold and release.
						var t := actor._blink_clock - actor._next_blink
						var expected := smoothstep(0.0, 0.08, t) - smoothstep(0.105, 0.24, t)
						assert(is_equal_approx(actor._blink_amount, expected))
					if face.get_blend_shape_value(blink) == 1.0:
						assert(is_zero_approx(face.get_blend_shape_value(wide)))
						peaks += 1
					if actor._blink_clock == 0.0: break
				assert(peaks > 0 and (hz == 60 or peaks == 1), "hz=%d offset=%d peaks=%d" % [hz, offset, peaks])
				assert(actor._blink_clock == 0.0 and actor._next_blink >= 2.8)
				assert(Vector2(face.get_blend_shape_value(blink), face.get_blend_shape_value(wide)) == rest)
		# A long stall must not replay an expired blink, even mid-closure.
		actor._next_blink = 0.01
		actor.animate(0.06)
		assert(face.get_blend_shape_value(blink) > rest.x)
		actor.animate_swim(0.5, 0.0, 1.0)
		assert(actor._blink_clock == 0.0 and actor._blink_amount == 0.0)
		assert(Vector2(face.get_blend_shape_value(blink), face.get_blend_shape_value(wide)) == rest)
	actor.free()
	print("CHARACTER_BLINK_OK rigs=3 rates=60/12/10 phases=", PHASES)
	quit()
