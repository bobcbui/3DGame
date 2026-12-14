extends SceneTree
const Audio := preload("res://games/princess/estate_combat_audio.gd")
const PREVIEW := "res://build/space-audio/"
const RATE := 32000

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var emitter:=Audio.new()
	root.add_child(emitter)
	assert(emitter._cache.is_empty() and emitter.get_child_count()==0)
	assert(not emitter.play(&"invalid"))
	emitter.cast(0)
	assert(emitter._cache.size()==1 and emitter._voices[0].playing)
	var initial:=emitter._voices[0].stream
	emitter.cast(0)
	assert(emitter.get_child_count()==1)
	emitter.cast(1,true)
	assert(emitter._cache.has(&"staff") and emitter._cache.has(&"fire"))
	emitter.cast(2)
	assert(emitter._cache.has(&"bow"))
	assert(emitter.play(&"hit"))
	for i in 64: assert(not emitter.play(&"hit"))
	assert(emitter.get_child_count()==Audio.LIMIT)
	for cue in [&"hurt",&"dodge",&"perfect",&"block",&"arrow_hit",&"spell_hit"]:
		assert(emitter.play(cue))
		assert(emitter.get_child_count()==Audio.LIMIT)
	assert(not emitter.play(&"perfect"))
	var success:=emitter._cache[&"perfect"]
	assert(success.get_length()<=.55 and success.data!=emitter._cache[&"dodge"].data)
	assert(Audio.CUES[&"perfect"][1]<Audio.CUES[&"dodge"][1])
	emitter.cast(0,false,"rising_slash")
	assert(emitter._voices.back().stream==emitter._cache[&"rising_slash"])
	emitter.cast(0,false,"finishing_slash")
	assert(emitter._voices.back().stream==emitter._cache[&"finishing_slash"])
	for voice in emitter._voices: voice.stop()
	for surface in Audio.STEPS: assert(emitter.play(surface))
	var hero:=Node3D.new()
	var wolf:=Node3D.new()
	root.add_child(hero)
	root.add_child(wolf)
	wolf.position=Vector3.RIGHT*14.
	emitter.growl(wolf,hero)
	assert(emitter._growls.is_empty())
	for i in 4:
		wolf.position=Vector3.RIGHT*(i-1.5)
		emitter.growl(wolf,hero)
		emitter.growl(wolf,hero)
		assert(emitter._growls.size()==mini(i+1,Audio.MAX_GROWLS))
		assert(is_equal_approx(emitter._growls.back().global_position.x,wolf.position.x))
		assert(emitter._growls.back().stream==emitter._cache[&"wolf"])
		while Time.get_ticks_msec()<emitter._next_ms[&"wolf"]: await process_frame
		await process_frame
	assert(hero.get_child_count()==Audio.MAX_GROWLS)
	var area:=Node3D.new()
	root.add_child(area)
	area.position=Vector3(-3.,0.,-8.)
	var charge:=Node3D.new()
	root.add_child(charge)
	charge.position=area.position
	emitter.landing(charge,&"omen",hero,0.)
	await create_timer(.064).timeout
	var warning:AudioStreamPlayer3D=emitter._fields.back()
	assert(warning.name==&"FieldSound" and warning.playing)
	assert(warning.stream==emitter._cache[&"omen"] and warning.stream.get_length()<.55)
	charge.free()
	await physics_frame
	assert(not warning.playing)
	for cue in [&"chain",&"frost",&"shower",&"starlight"]:
		emitter.landing(area,cue,hero,.025)
		if cue==&"chain":
			for i in 4: emitter.landing(area,cue,hero,.025)
		assert(not emitter._cache.has(cue))
		await create_timer(.065).timeout
		assert(emitter._fields.back().stream==emitter._cache[cue])
		assert(emitter._fields.back().global_position.is_equal_approx(area.position+Vector3.UP*.65))
		if cue==&"chain":
			assert(emitter._fields.size()==2 and emitter._cache[cue].get_length()<1.24)
	assert(emitter._fields.size()==Audio.MAX_FIELDS)
	while Time.get_ticks_msec()<emitter._next_ms[&"omen"]: await process_frame
	charge=Node3D.new()
	root.add_child(charge)
	emitter.landing(charge,&"omen",hero,0.)
	await create_timer(.055).timeout
	warning=emitter._fields.back()
	assert(warning.playing and warning.stream==emitter._cache[&"omen"])
	for cue in [&"roots",&"moon",&"magma"]:
		emitter.landing(area,cue,hero,.025)
		assert(not emitter._cache.has(cue))
		await create_timer(.065).timeout
		assert(emitter._fields.back().stream==emitter._cache[cue])
		assert(emitter._fields.size()==Audio.MAX_FIELDS)
	# The warning voice now carries the magma tail. Cancelling the previous
	# telegraph must leave that unrelated sound alone.
	assert(warning==emitter._fields.back())
	charge.free()
	assert(warning.playing)
	var previous:AudioStreamPlayer3D=emitter._fields.back()
	emitter.landing(area,&"frost",hero,.18)
	area.free()
	await create_timer(.25).timeout
	assert(emitter._fields.back()==previous)
	for cue in [&"quake",&"chime",&"frost_wing",&"moon_claw",&"star_pollen",&"pond_wave",&"spore_pop",&"fox_rush"]:
		emitter.landing(wolf,cue,hero,0.)
		if cue==&"fox_rush": emitter.landing(wolf,cue,hero,0.)
		await create_timer(.055).timeout
		assert(emitter._fields.back().stream==emitter._cache[cue])
	var rush:=emitter._cache[&"fox_rush"]
	assert(&"fox_rush" in Audio.FIELD_CUES and rush.get_length()<.5)
	assert(emitter._fields.back().volume_db<Audio.CUES[&"dodge"][1])
	assert(rush.data!=emitter._cache[&"dodge"].data and rush.data!=emitter._cache[&"grass"].data)
	assert(emitter._fields[-2].stream==emitter._cache[&"spore_pop"])
	hero.free()
	wolf.free()
	assert(emitter._cache.size()==Audio.CUES.size() and emitter.get_child_count()==Audio.LIMIT)
	# Cooldowns follow the device clock, including fixed-fps test runs.
	while Time.get_ticks_msec() < emitter._next_ms[&"sword"]: await process_frame
	await process_frame
	assert(emitter.play(&"sword"))
	assert(emitter._voices.back().stream==initial)
	assert(DirAccess.make_dir_recursive_absolute(PREVIEW)==OK)
	for cue: StringName in Audio.CUES:
		var clip:AudioStreamWAV=emitter._cache[cue]
		assert(clip.mix_rate==RATE and not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS)
		assert(clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.get_length()<=1.26)
		var pcm:=clip.data
		var peak:=0
		var energy:=0.
		var mean:=0.
		for i in range(0,pcm.size(),2):
			var value:=pcm.decode_s16(i)
			peak=maxi(peak,absi(value))
			energy+=value*value
			mean+=value
		var rms:=sqrt(energy*2./pcm.size())
		assert(peak==23000 and rms>1000. and rms<9500. and absf(mean*2./pcm.size())<80.)
		assert(pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0)
		print(cue," peak=",peak," rms=",roundi(rms))
		assert(clip.save_to_wav(PREVIEW+String(cue)+".wav")==OK)
	var preview_ok:=_preview(emitter)
	emitter.free()
	if not preview_ok:
		quit(1)
		return
	print("ESTATE_COMBAT_AUDIO_OK")
	quit()

# Audition all cuts, then hear them combined at the same relative levels
# as gameplay. Only the offline preview has a final listening gain.
func _preview(emitter: Audio) -> bool:
	var mix:=PackedFloat32Array()
	mix.resize(RATE*32)
	for event in [[0.1,"sword"],[.67,"staff"],[1.61,"bow"],[2.27,"fire"],
			[3.70,"hit"],[4.12,"hurt"],[4.78,"dodge"],[5.30,"block"],
			[6.30,"sword"],[6.37,"hit"],[6.86,"dodge"],[7.19,"block"],
			[7.72,"bow"],[7.89,"arrow_hit"],[8.36,"staff"],[8.36,"fire"],[8.64,"spell_hit"],
			[9.8,"sword"],[9.94,"hit"],[10.35,"rising_slash"],[10.5,"hit"],
			[10.9,"finishing_slash"],[11.08,"hit"],[12.0,"grass"],[12.35,"grass"],[12.8,"stone"],[13.15,"stone"],
			[13.67,"wade"],[14.07,"wade"],[14.6,"wolf"],[15.32,"wolf"],
			[16.0,"frost"],[17.39,"shower"],[18.65,"starlight"],
			[20.10,"omen"],[20.75,"roots"],[21.89,"omen"],[22.52,"moon"],[23.78,"omen"],[24.44,"magma"],
			[26.0,"chain"],[27.42,"staff"],[27.42,"chain"],[27.42,"hit"],
			[28.8,"perfect"],[29.55,"dodge"],[29.65,"perfect"],
			[30.42,"fox_rush"],[31.12,"dodge"],[31.23,"fox_rush"]]:
		var cue:=StringName(event[1])
		var offset:=roundi(event[0]*RATE)
		var gain:=db_to_linear(Audio.CUES[cue][1])
		var pcm:=emitter._cache[cue].data
		for i in range(0,pcm.size(),2):
			mix[offset+(i>>1)]+=gain*pcm.decode_s16(i)
	var bytes:=PackedByteArray()
	bytes.resize(mix.size()*2)
	for i in mix.size():
		assert(absf(mix[i])<10922.)
		bytes.encode_s16(i*2,roundi(mix[i]*3.))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	wave.data=bytes
	return wave.save_to_wav(PREVIEW+"combat.wav")==OK
