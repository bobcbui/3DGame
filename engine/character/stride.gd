extends RefCounted
## Analytic gait in the unscaled bind frame. Phase zero is left heel strike.
## The existing foot solver handles ground contact, slope and toe clearance.

static func sample(track: int, phase: float, run: float) -> Vector3:
	var wave := phase * TAU
	var twist := cos(wave)
	var swing := sin(wave)
	if track < 4:
		match track:
			0:
				var drop := lerpf(.046, .091, run)
				var bounce := lerpf(.021, .043, run) * cos(2. * wave - run * 1.2)
				return Vector3(-.026 * swing * (1. - .48 * run), -drop - bounce, -.012 * sin(2. * wave))
			1: return Vector3(.014 * swing, -twist * (.099 + .06 * run), .046 * swing)
			2: return Vector3(.013 * cos(2. * wave), twist * (.115 + .13 * run), -.041 * swing)
			3: return Vector3(.015 * sin(2. * wave), .037 * twist, -.014 * swing)
	var left := track < 8
	var side := -1. if left else 1.
	var cycle := fposmod(phase + (0. if left else .5), 1.)
	var stance := lerpf(.60, .31, run)
	var flight := clampf((cycle - stance) / (1. - stance), 0., 1.)
	match track % 4:
		0:
			# Follow the ground during stance. A cubic return matches both
			# the position and velocity of the next stride at heel strike.
			var stride := lerpf(1.39, 3.20, run)
			var arc := sin(PI * flight)
			var reach := stride * (cycle - smoothstep(0., 1., flight)) - .33
			reach -= (.12 + .16 * run) * smoothstep(.28, .62, cycle) * (1. - smoothstep(.64, .95, cycle))
			var lift := (.105 + .28 * run) * arc * arc * (1. + .45 * run * sin(TAU * flight))
			return Vector3(side * (.018 + .024 * arc), lift, reach)
		1:
			var roll := smoothstep(.46 * stance, .84 * stance, cycle) * (1. - smoothstep(.23, .83, flight))
			var land := smoothstep(.62, .89, flight) + 1. - smoothstep(0., .165, cycle)
			return Vector3(.22 * land - (.60 + .46 * run) * roll, 0., 0.)
		_:
			var angle := cos(TAU * (cycle - .04)) * (.36 + .37 * run)
			if track % 4 == 3: angle -= .41 + .97 * run
			return Vector3(side * (.34 - .12 * float(track % 4 == 3)), -cos(angle), sin(angle))
