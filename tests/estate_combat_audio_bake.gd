extends SceneTree
## Offline deterministic sound design. Run with --headless --script res://tests/estate_combat_audio_bake.gd.
## No instruments, samples, imported sound files or external plugins are required.
const Audio := preload("res://games/princess/estate_combat_audio.gd")
const RATE := 32000
const LENGTHS := {"sword":.43, "rising_slash":.53, "finishing_slash":.75, "staff":.82, "bow":.48, "fire":1.25,
	"hit":.29, "hurt":.41, "dodge":.39, "perfect":.48, "block":.62,
	"frost":1.25,"shower":1.10,"starlight":1.24,"chain":1.10,
	"omen":.52,"roots":.94,"moon":1.14,"magma":1.23,
	"quake":.94,"chime":1.17,
	"frost_wing":.86,"arrow_hit":.31,"spell_hit":.51,"moon_claw":.58,"star_pollen":.79,
	"pond_wave":.78,"spore_pop":.73,"fox_rush":.43,
	"grass":.29,"stone":.26,"wade":.39,"wolf":.47}
var samples := PackedFloat32Array()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(Audio.BANK)
	var selected:=OS.get_cmdline_user_args()
	for id: String in LENGTHS:
		if not selected.is_empty() and not id in selected: continue
		rng.seed = id.hash()
		samples.resize(roundi(LENGTHS[id]*RATE))
		samples.fill(0.)
		_compose(id)
		var clip := _finish()
		if ResourceSaver.save(clip, Audio.BANK+id+".res") != OK:
			quit(1)
			return
	print("ESTATE_COMBAT_BAKE_OK")
	quit()

# Damped modes with a fast initial pitch bend. Separate amplitude and pitch
# decay make the pluck settle into a stable note after the attack.
func _mode(at: float, hz: float, bend: float, amp: float, decay: float, attack:=.002) -> void:
	var start:=roundi(at*RATE)
	var phase:=0.
	for i in range(start, mini(samples.size(), start+int(decay*6*RATE))):
		var t:=float(i-start)/RATE
		phase += TAU*(hz+bend*exp(-t*66.))/RATE
		samples[i]+=amp*sin(phase)*exp(-t/decay)*smoothstep(0.,attack,t)

# Constant peak-gain bandpass. Sweep the centre during the burst to suggest
# motion rather than layering white noise over a pitched oscillator.
func _air(at: float, length: float, low: float, high: float, q: float, amp: float, rise:=.18) -> void:
	var start:=roundi(at*RATE)
	var count:=roundi(length*RATE)
	var z1:=0.
	var z2:=0.
	for i in range(start, mini(start+count,samples.size())):
		var p:=float(i-start)/count
		var w:=TAU*lerpf(low,high,smoothstep(0.,.9,p))/RATE
		var a:=sin(w)*.5/q
		var x:=rng.randf_range(-1.,1.)*a/(1.+a)
		var y:=x+z1
		z1=z2+2.*cos(w)*y/(1.+a)
		z2=-x-(1.-a)*y/(1.+a)
		samples[i]+=amp*y*smoothstep(0.,rise,p)*(1.-smoothstep(rise,1.,p))

# Irregular voiced pulses through three resonances, with noise between pulses.
func _snarl() -> void:
	var phase:=.0
	var drift:=0.
	var body:=0.
	var rasp:=0.
	var nose:=0.
	var throat:=0.
	var lips:=0.
	var air:=0.
	for i in samples.size():
		var t:=i/float(RATE)
		var env:=smoothstep(.0,.062,t)*(1.-smoothstep(.21,.45,t))
		env*=.83+.13*cos(t*116.)+.09*sin(77.*t)+.074*sin(144.*t)
		var hz:=50.+25.*exp(-9.*t)+6.*sin(TAU*t*13.)
		phase+=(hz+drift)/RATE
		if phase>=1.:
			phase-=1.
			drift=rng.randf_range(-19.,19.)
		var breath:=rng.randf_range(-1.,1.)
		var pulse:=exp(-phase*23.)+(.19+.54*exp(-phase*6.))*breath
		var opening:=1.-smoothstep(.05,.36,t)
		# Two-pole resonators. The first two open on the accented syllable.
		var next:=2.*.984*cos(TAU*(329.+32.*opening)/RATE)*body-.984*.984*throat+pulse
		throat=body
		body=next
		next=2.*.978*cos(TAU*(830.+182.*opening)/RATE)*rasp-.978*.978*lips+pulse
		lips=rasp
		rasp=next
		next=2.*.954*cos(TAU*1870./RATE)*nose-.954*.954*air+pulse
		air=nose
		nose=next
		samples[i]+=env*(.117*(body-throat)+.132*(rasp-lips)+.083*(nose-air))

# Rapid, irregular pulses in the arc resolve into a clear ringing partial.
func _arc(at:float,hz:float,gain:float) -> void:
	var offset:=roundi(at*RATE)
	var phase:=0.
	var vibrato:=0.
	for i in roundi(.51*RATE):
		var t:=i/float(RATE)
		var charge:=exp(-t*8.)
		phase+=TAU*(hz+1600.*exp(-t*32.)+95.*sin(t*232.)*charge)/RATE
		vibrato+=TAU*(68.+121.*charge+37.*sin(t*97.))/RATE
		var pulse:=1.-charge*(.45-.45*cos(vibrato))
		var wave:=sin(phase+charge*1.82*sin(phase*.713))+.21*sin(phase*2.014)
		samples[offset+i]+=gain*wave*pulse*smoothstep(0.,.004,t)*exp(-t*11.)

func _compose(id: String) -> void:
	match id:
		"grass":
			_air(0.,.123,325.,104.,1.26,1.15,.11)
			_mode(.004,87.,110.,.19,.029,.009)
			_air(.009,.216,4400.,1520.,.88,.26,.27)
			for blade in 8:
				var freq:=rng.randf_range(2430.,7400.)
				_air(rng.randf_range(.01,.15),.019,freq,freq*.84,1.3,.39,.16)
		"stone":
			_air(0.,.079,2440.,470.,.85,.83,.056)
			_air(.064,.084,1308.,416.,.94,.57,.08)
			_mode(0.,207.,136.,.51,.021,.001)
			_mode(.001,826.,65.,.14,.018)
			_mode(.063,149.,84.,.36,.029)
		"wade":
			_air(0.,.194,631.,140.,.88,2.2,.1)
			_air(.017,.285,3482.,1150.,.61,.36,.19)
			for drop in 22:
				var hz:=rng.randf_range(405.,2890.)
				_mode(rng.randf_range(.027,.264),hz,-hz*.48,.233,.012,.0016)
		"quake":
			# Two near-simultaneous stone contacts, a low settling rumble
			# and a few small, much later landings on the surrounding turf.
			for at:float in [.0,.027]:
				_mode(at,64.,111.,.86,.18)
				_mode(at,116.,126.,.41,.096)
				_air(at,.125,2750.,360.,.68,1.1,.025)
				_air(at,.51,420.,75.,.71,2.4,.062)
			for i in 16:
				var at:=rng.randf_range(.14,.64)
				_mode(at,rng.randf_range(306.,943.),41.,.105,.031)
				_air(at,.053,2770.,880.,1.3,.36,.058)
		"chime":
			_mode(.0,554.37,15.,.56,.24)
			_mode(.0,1120.,-18.,.24,.12)
			_mode(.096,830.61,8.,.38,.26)
			_mode(.097,1663.,18.,.13,.14)
			_air(.0,.17,3980.,1740.,1.6,.20,.056)
		"wolf":
			_snarl()
			_air(.005,.421,1820.,335.,1.1,.49,.21)
			_air(.134,.287,6410.,2160.,1.3,.31,.29)
		"omen":
			# A rising fifth with a slightly longer, brighter second pulse.
			_air(.0,.29,520.,2730.,1.8,.25,.49)
			for note in [[.0,493.88,.047],[.15,739.99,.086]]:
				var t:float=note[0]
				var f:float=note[1]
				_mode(t,f,-41.,.29,note[2],.007)
				_mode(t,f*2.014,11.,.103,note[2]*.72,.004)
				_mode(t+.005,f*3.11,22.,.046,.051)
				_air(t,.063,3200.,1150.,1.31,.25,.1)
		"roots":
			# A trunk splits in three uneven strokes, then sheds loose bark.
			_mode(.003,82.,137.,.38,.084)
			_air(.0,.43,396.,106.,.83,1.56,.095)
			for split in [[.0,231.],[.051,176.],[.143,113.]]:
				var t:float=split[0]
				var f:float=split[1]
				_mode(t,f,39.,.47,.044)
				_mode(t+.001,f*2.49,81.,.23,.028)
				_air(t,.056,3010.,362.,1.17,1.03,.044)
			for chip in 26:
				var t:=rng.randf_range(.08,.74)
				var f:=rng.randf_range(270.,1380.)
				_air(t,.032,f*2.75,f,.95,.67*(1.-t),.08)
				_mode(t,f,37.,.19*(1.-t),.024)
		"moon":
			# One glassy strike breaks into a falling cascade of smaller chimes.
			_air(.0,.128,6100.,1930.,1.12,.65,.037)
			_mode(.001,196.,116.,.22,.054)
			_mode(.0,1046.5,29.,.24,.26)
			_mode(.003,2098.,47.,.13,.18)
			_mode(.007,3819.,41.,.061,.117)
			for pair in [[.041,3136.],[.102,2349.32],[.193,1567.98],[.321,1174.66]]:
				_mode(pair[0],pair[1],26.,.111,.138)
				_mode(pair[0],pair[1]*1.007,14.,.036,.19)
			_air(.013,.9,5360.,1030.,2.15,.27,.17)
		"magma":
			# Low pressure wave, a plume of hot air, then sputtering bubbles.
			_mode(.0,61.,171.,.61,.183,.006)
			_mode(.011,116.,125.,.32,.124)
			_air(.0,.784,493.,87.,.68,2.31,.105)
			_air(.021,.55,750.,2530.,.76,.61,.28)
			_air(.146,1.03,1170.,184.,1.01,.54,.14)
			for bubble in 21:
				var t:=rng.randf_range(.17,1.07)
				var f:=rng.randf_range(197.,690.)
				_mode(t,f,-f*.65,.38*(1.1-t),.03,.005)
				_air(t,.055,f*4.,f,.91,.69*(1.08-t),.09)
		"sword":
			_air(0.,.224,4200.,530.,1.4,.68,.24)
			_air(.012,.265,1270.,140.,1.65,1.92,.23)
			_air(.026,.13,7400.,2120.,2.4,.23)
			_mode(.046,1170.,390.,.072,.043)
			_mode(.049,2410.,180.,.039,.064)
		"rising_slash":
			# The bright partials rise as the hand lifts from the left hip.
			_air(.02,.245,560.,3450.,1.35,1.04,.42)
			_air(.055,.186,1300.,6900.,2.05,.65,.49)
			_air(.083,.218,1810.,440.,1.45,1.15,.23)
			_mode(.118,1318.,-174.,.079,.076,.012)
			_mode(.128,2660.,-375.,.036,.062,.009)
		"finishing_slash":
			_air(.005,.31,2470.,255.,.92,1.32,.49)
			_air(.074,.195,6540.,1050.,2.1,.62,.38)
			_air(.112,.315,730.,112.,1.1,2.08,.18)
			_mode(.147,131.,155.,.28,.074,.017)
			_mode(.16,784.,209.,.092,.124,.014)
			_mode(.163,1585.,112.,.049,.089,.014)
			_mode(.172,2352.,24.,.024,.096,.016)
		"staff":
			_air(0.,.264,370.,2200.,1.35,.68,.26)
			_mode(0.,146.,205.,.205,.044)
			for pair in [[0.,587.33],[.042,880.],[.097,1174.66]]:
				_mode(pair[0],pair[1],-48.,.14,.14,.011)
				_mode(pair[0],pair[1]*2.012,18.,.038,.085,.006)
				_mode(pair[0],pair[1]*.996,-42.,.043,.20,.013)
			_air(.086,.49,3400.,720.,2.3,.19)
		"bow":
			_air(0.,.048,6900.,1120.,1.1,.80,.04)
			_mode(0.,156.,156.,.41,.047)
			for partial in [1.,2.012,3.036,4.074,6.18]:
				_mode(.004,274.*partial,64.*partial,.295/partial,.105/sqrt(partial),.001)
			_air(.013,.259,2650.,610.,2.1,.68,.15)
			_air(.026,.194,1120.,240.,1.3,.61)
		"fire":
			_air(.025,.39,820.,175.,.72,1.94,.16)
			_air(.036,.67,2870.,390.,.76,.48,.13)
			_mode(.046,74.,132.,.32,.094,.012)
			_air(.087,1.11,430.,158.,.81,.83,.14)
			for i in 36:
				var t:=rng.randf_range(.084,1.12)
				var freq:=rng.randf_range(1600.,7200.)
				_air(t,rng.randf_range(.008,.038),freq,freq*.48,1.15,
					rng.randf_range(.11,.44)*(1.-t*.72),.065)
		"chain":
			# Two jagged flashes echo the staff's D and A. Tiny discharges
			# split the leading edge while the pressure rolls away below it.
			for pulse in 2:
				var start:=.22*pulse
				var gain:=1. if pulse==0 else .48
				_arc(start+.009,587.33 if pulse==0 else 880.,.41*gain)
				_air(start,.062,6800.,2410.,1.58,.37*gain,.046)
				_air(start+.041,.175,1610.,236.,.89,.61*gain,.136)
				for n in 11:
					var t:=start+.001+.138*pow(rng.randf(),1.8)
					var hz:=rng.randf_range(1640.,5360.)
					_air(t,rng.randf_range(.006,.024),hz,hz*.48,1.34,.78*gain,.046)
					_mode(t,hz*.31,hz*.86,.148*gain,.009,.0006)
			_mode(.046,73.42,128.,.31,.142,.012)
			_mode(.056,146.83,53.,.144,.131,.012)
			_air(.045,.604,298.,83.,.71,1.56,.118)
			_air(.211,.821,475.,119.,.94,.61,.186)
			_mode(.231,440.,38.,.062,.214,.018)
			_mode(.237,443.,11.,.031,.264,.016)
		"frost":
			# A dry fracture followed by spreading, increasingly fine resonances.
			_air(.0,.128,6800.,1480.,.85,.76,.045)
			_air(.02,.34,420.,160.,1.1,1.32,.19)
			_mode(.006,116.,100.,.35,.064)
			for n in 3:
				var t:=n*.077+.012
				var f:float=[740.,1108.73,1479.98][n]
				_mode(t,f,62.,.145,.195,.004)
				_mode(t+.012,f*1.009,14.,.077,.22,.005)
				_mode(t+.004,f*2.71,96.,.072,.082)
				_air(t,.071,4410.,887.,1.84,.52,.085)
			for n in 19:
				var t:=rng.randf_range(.03,.78)
				var f:=rng.randf_range(1800.,6490.)
				_air(t,.028,f*1.33,f,.74,.28*(1.-t),.09)
				_mode(t,f,126.,.071*(1.-t),.053)
			_air(.12,1.12,4500.,1150.,1.19,.21,.19)
		"shower","starlight":
			var stars:=id=="starlight"
			for n in 3:
				var t:=n*.215
				var weight:=1.-n*.13
				# The first trailing whistle reaches the floor at 150ms.
				_air(t,.18,3680.-n*260.,430.,3.,weight*.56,.68)
				_air(t+.145,.148,2360.,286.,1.14,weight*.71,.092)
				_mode(t+.15,96.+n*9.,88.,weight*.25,.063)
				if stars:
					var f:float=[659.26,987.77,1318.51][n]
					_mode(t+.07,f,-164.,.19,.23,.064)
					_mode(t+.15,f*2.004,37.,.072,.16,.014)
					_mode(t+.17,f*1.498,-53.,.093,.14,.016)
				else:
					for i in 7:
						var drop:=t+.15+rng.randf_range(.0,.116)
						var f:=rng.randf_range(1370.,4590.)
						_air(drop,.047,f,f*.33,.84,weight*.28,.045)
						_mode(drop,f*.27,92.,.092,.021)
			_air(.49,.56,2090.,391.,1.29,.22,.21)
		"frost_wing":
			# Two gusts of air with a few much lighter crystal overtones.
			_air(0.,.31,2480.,320.,.82,1.22,.09)
			_air(.023,.58,721.,179.,1.10,1.87,.14)
			_air(.076,.49,3908.,1210.,.9,.27,.29)
			for i in 5:
				_mode(.062+.036*i,1108.*[1.,1.5,2.,1.25,.75][i],36.,.083,.098)
		"fox_rush":
			# Two soft forepaw contacts in the grass. The trailing petals
			# flutter farther apart as the brush of air dies away.
			_air(0.,.205,1650.,268.,1.35,1.14,.12)
			for i in 2:
				var at:=i*.039
				var weight:=1.-i*.33
				_air(at,.081,511.,122.,.9,1.02*weight,.068)
				_mode(at+.001,128.-i*17.,140.,.31*weight,.026,.003)
				_air(at+.005,.091,3960.,940.,1.46,.52*weight,.075)
			_air(.047,.215,2800.,973.,1.03,.34,.2)
			for i in 7:
				var at:=.073+i*(.018+.0044*i)+rng.randf_range(-.008,.008)
				var hz:=rng.randf_range(2540.,4950.)
				var weight:=1.-.084*i
				_air(at,.044,hz,hz*.62,1.17,.38*weight,.19)
				_air(at+.016,.032,hz*.42,hz*.83,1.48,.26*weight,.32)
		"pond_wave":
			# A hollow knock from the shell, a short crest, then drops
			# with a rising pitch as the water traps smaller bubbles.
			_mode(.0,139.,81.,.42,.059)
			_mode(.001,354.,55.,.22,.039)
			_air(.0,.28,910.,219.,.83,1.74,.14)
			_air(.041,.49,3654.,1326.,1.32,.70,.23)
			for i in 16:
				var at:=.061+.031*i+rng.randf_range(-.012,.012)
				var base:=rng.randf_range(579.,1390.)+i*44.
				_mode(at,base,-base*.44,.094-.0037*i,.026)
				_air(at,.069,base*2.,518.,1.01,.28,.11)
		"spore_pop":
			# Elastic cap, a dry puff and little seeds scattering on grass.
			_mode(0.,185.,416.,.61,.047)
			_mode(.003,398.,710.,.25,.033)
			_air(0.,.23,1412.,354.,.74,.96,.09)
			_air(.026,.37,3812.,1451.,.97,.56,.16)
			for i in 9:
				var at:=.061+.051*i+rng.randf_range(-.015,.015)
				var hz:=rng.randf_range(861.,1760.)
				_mode(at,hz,hz*.44,.12-.008*i,.024)
				_air(at,.058,hz*2.,776.,.73,.17,.05)
		"star_pollen":
			# A soft case splitting open, then three light, detuned partials
			# lifting away with the powder.
			_air(0.,.16,2890.,313.,1.14,1.35,.064)
			_mode(.002,162.,245.,.48,.046)
			_air(.022,.48,768.,3932.,.87,.46,.22)
			for i in 3:
				var t:=.012+i*.078
				var tone:float=[659.,988.,1318.5][i]
				_mode(t,tone,61.,.176-.032*i,.122,.005)
				_mode(t+.006,tone*2.009,34.,.061-.014*i,.084,.004)
				_air(t,.059,4570.,1805.,1.67,.33,.14)
		"moon_claw":
			# The talons rake in quick succession, with a lower, softer
			# backbeat as the wings open to brake.
			_air(0.,.154,2030.,242.,.91,1.28,.085)
			for i in 3:
				var t:=.014+.034*i
				_air(t,.082,5280.-530.*i,1050.,1.95,.74,.078)
				_mode(t,925.-121.*i,271.,.116,.041)
			_air(.071,.36,388.,116.,.86,1.51,.115)
			_air(.121,.344,1560.,440.,.62,.54,.17)
			_mode(.075,143.,54.,.43,.062)
		"arrow_hit":
			_air(0.,.043,5700.,1960.,.74,.77,.035)
			_air(.016,.096,1020.,215.,.91,.69,.07)
			_mode(.001,138.,216.,.8,.031,.0008)
			_mode(.005,328.,91.,.39,.047,.001)
			_mode(.008,882.,16.,.156,.073,.001)
		"spell_hit":
			_air(0.,.136,3110.,815.,.83,.81,.12)
			_mode(.003,160.,141.,.50,.044,.001)
			_mode(.008,831.,88.,.39,.067)
			_mode(.026,1246.,31.,.18,.097)
			_mode(.041,1688.,12.,.13,.092)
		"hit":
			_air(0.,.056,5000.,860.,.83,.65,.04)
			_air(.003,.105,1360.,270.,1.15,1.32,.09)
			_mode(0.,119.,245.,.68,.036,.001)
			_mode(.003,314.,133.,.21,.027)
			_mode(.009,928.,33.,.067,.046)
		"hurt":
			_mode(0.,76.,176.,.62,.077)
			_mode(.012,137.,135.,.32,.058)
			_air(.004,.128,2170.,290.,.89,1.13,.08)
			_air(.042,.231,590.,150.,.70,1.61,.18)
			_mode(.077,93.,69.,.26,.049)
		"dodge":
			_air(0.,.206,290.,1540.,1.85,.89,.38)
			_air(.035,.256,1280.,190.,1.37,1.6,.28)
			_air(.090,.218,3500.,960.,1.1,.26,.16)
			_air(.163,.089,715.,235.,1.3,.96,.08)
		"perfect":
			# An airy rising fifth above the existing dodge. Round the
			# attacks and let the high partials die before the warm body.
			_air(0.,.152,610.,2270.,1.95,.29,.28)
			_air(.044,.222,1720.,540.,1.38,.16,.19)
			_mode(.001,293.66,-26.,.125,.058,.008)
			_mode(.002,587.33,-28.,.255,.069,.006)
			_mode(.003,1176.,-18.,.101,.057,.006)
			_mode(.007,1778.,-11.,.041,.037,.007)
			_mode(.047,880.,-15.,.201,.11,.010)
			_mode(.054,884.,-13.,.055,.112,.014)
			_mode(.058,1764.,-14.,.046,.059,.012)
			_mode(.079,1318.51,-9.,.061,.085,.017)
		"block":
			_air(0.,.063,6800.,1760.,.9,.72,.05)
			_mode(0.,159.,148.,.46,.04)
			for part in [[466.,.18,.106],[736.,.16,.095],[1217.,.12,.126],[2139.,.078,.15],[3460.,.047,.117]]:
				_mode(.002,part[0],23.,part[1],part[2],.001)
				_mode(.006,part[0]*1.008,-9.,part[1]*.36,part[2])

func _finish() -> AudioStreamWAV:
	var dry:=samples.duplicate()
	for tap in [[.018,.126],[.031,-.088],[.047,.068],[.064,.054],[.101,-.036]]:
		var offset:=roundi(RATE*tap[0])
		for i in range(offset,samples.size()):
			samples[i]+=dry[i-offset]*tap[1]
	var peak:=.0001
	for i in samples.size():
		samples[i]=tanh(samples[i]*1.48)*smoothstep(0.,.026,(samples.size()-i-1.)/RATE)
		peak=maxf(peak,absf(samples[i]))
	var data:=PackedByteArray()
	data.resize(samples.size()*2)
	for i in samples.size(): data.encode_s16(i*2,roundi(samples[i]*23000./peak))
	var clip:=AudioStreamWAV.new()
	clip.mix_rate=RATE
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.data=data
	return clip
