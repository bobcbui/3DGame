extends Node
## Separate nearby creatures from local cues so a pack cannot cut off player feedback.
const BANK := "res://games/princess/assets/combat_audio/"
const WEAPONS := [&"sword", &"staff", &"bow"]
const LIMIT := 5
const MAX_GROWLS := 2
const MAX_ALLIES := 3
const MAX_FIELDS := 3
const FIELD_CUES := [&"shower",&"starlight",&"frost",&"chain",&"omen",&"roots",&"moon",&"magma",
	&"quake",&"chime",&"frost_wing",&"moon_claw",&"star_pollen",&"pond_wave",&"spore_pop",&"fox_rush"]
const STEPS := [&"grass",&"stone",&"wade"]
# Minimum separation in milliseconds and playback level in dB.
const CUES := {
	&"rising_slash": [95,-13.5], &"finishing_slash": [95,-12.5],
	&"quake": [115,-10.5], &"chime": [140,-15.],
	&"frost_wing": [110,-12.], &"arrow_hit": [62,-13.], &"spell_hit": [94,-14.],
	&"moon_claw": [120,-13.], &"star_pollen": [120,-13.5], &"pond_wave": [120,-12.],
	&"spore_pop": [120,-13.], &"fox_rush": [120,-15.],
	&"sword": [95, -13.0], &"staff": [110, -14.5], &"bow": [90, -13.0],
	&"frost": [95,-13.5], &"shower": [100,-14.], &"starlight": [100,-15.], &"chain": [110,-15.],
	&"omen": [180,-11.0], &"roots": [115,-13.], &"moon": [115,-15.], &"magma": [130,-13.],
	&"fire": [240, -15.0], &"hit": [76, -13.5], &"hurt": [120, -12.5],
	&"dodge": [135, -14.0], &"perfect": [240, -17.5], &"block": [110, -13.0],
	&"grass": [92,-22.], &"stone": [92,-23.], &"wade": [92,-21.], &"wolf": [90,-14.],
}

static var _clips: Dictionary[StringName, AudioStreamWAV] = {}
var _cache: Dictionary[StringName, AudioStreamWAV] = {}
var _voices: Array[AudioStreamPlayer] = []
var _last_frame: Dictionary[StringName, int] = {}
var _next_ms: Dictionary[StringName, int] = {}
var _variation := RandomNumberGenerator.new()
var _growls: Array[AudioStreamPlayer3D] = []
var _allies: Array[AudioStreamPlayer3D] = []
var _fields: Array[AudioStreamPlayer3D] = []
var _warnings: Dictionary[AudioStreamPlayer3D, Node3D] = {}

static func cast_sound(weapon:int,move:String) -> StringName:
	if weapon==0 and move in ["rising_slash","finishing_slash"]: return StringName(move)
	return WEAPONS[weapon]

func cast(weapon: int, fiery := false, move := "") -> void:
	if weapon < 0 or weapon >= WEAPONS.size(): return
	if play(cast_sound(weapon,move)) and fiery:
		play(&"fire")

func _ready_to_play(cue: StringName) -> bool:
	if not is_inside_tree() or not CUES.has(cue): return false
	var frame := Engine.get_process_frames()
	var now := Time.get_ticks_msec()
	if _last_frame.get(cue, -1) == frame or now < _next_ms.get(cue, 0): return false
	_last_frame[cue] = frame
	_next_ms[cue] = now + CUES[cue][0]
	return _load_clip(cue)

static func clip_for(cue:StringName) -> AudioStreamWAV:
	if not _clips.has(cue):
		var stream := load(BANK + String(cue) + ".res") as AudioStreamWAV
		if stream: _clips[cue]=stream
		return stream
	return _clips[cue]

func _load_clip(cue:StringName) -> bool:
	if not _cache.has(cue):
		var clip:=clip_for(cue)
		if not clip: return false
		_cache[cue]=clip
	return true

func growl(wolf:Node3D,hero:Node3D) -> void:
	if not wolf.is_visible_in_tree() or not hero.is_inside_tree(): return
	var distance:=wolf.global_position.distance_to(hero.global_position)
	if distance>=12. or not _ready_to_play(&"wolf"): return
	_spatial(_growls,MAX_GROWLS,&"wolf",hero,wolf.global_position+Vector3.UP*.77,-24.*smoothstep(3.,12.,distance))

# Party sounds have their own voices. They never consume a local cooldown or
# interrupt a wolf warning, even when two players choose the same weapon.
func nearby(cue:StringName,at:Vector3,hero:Node3D) -> void:
	var distance:=at.distance_to(hero.global_position)
	if distance>=28. or not CUES.has(cue) or not _load_clip(cue): return
	_spatial(_allies,MAX_ALLIES,cue,hero,at+Vector3.UP*1.1,-5.-32.*smoothstep(2.,28.,distance))

# Bind to the visual so an unloaded room cannot emit a late impact.
# One spatial voice covers a whole spell, including all three falling waves.
func landing(effect:Node3D,cue:StringName,hero:Node3D,delay:float) -> void:
	if not effect.is_inside_tree() or not hero.is_inside_tree() or not CUES.has(cue): return
	var landing_sound:=effect.create_tween()
	if delay>0.: landing_sound.tween_interval(delay)
	landing_sound.tween_callback(func():
		if not is_instance_valid(hero) or not hero.is_inside_tree() or not effect.is_visible_in_tree(): return
		var at:=effect.global_position
		var distance:=at.distance_to(hero.global_position)
		if distance>=44. or not _ready_to_play(cue): return
		_spatial(_fields,MAX_FIELDS,cue,hero,at+Vector3.UP*.65,-26.*smoothstep(3.,44.,distance))
		# Cancelling a wind-up must silence its warning, even after playback
		# started. A recycled voice no longer belongs to that warning.
		var voice:AudioStreamPlayer3D=_fields.back()
		var old = _warnings.get(voice)
		if is_instance_valid(old) and old.tree_exiting.is_connected(voice.stop):
			old.tree_exiting.disconnect(voice.stop)
		_warnings.erase(voice)
		if cue==&"omen":
			effect.tree_exiting.connect(voice.stop,CONNECT_ONE_SHOT)
			_warnings[voice]=effect
	)

func _spatial(pool:Array[AudioStreamPlayer3D],limit:int,cue:StringName,hero:Node3D,at:Vector3,gain:float) -> void:
	var voice:AudioStreamPlayer3D
	if pool.size()<limit:
		voice=AudioStreamPlayer3D.new()
		voice.name="WolfCall" if cue==&"wolf" else ("FieldSound" if cue in FIELD_CUES else "AllyCast")
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.top_level=true
		hero.add_child(voice)
	else:
		voice=pool.pop_front()
		voice.stop()
	pool.append(voice)
	voice.global_position=at
	voice.stream=_cache[cue]
	# Stereo follows the camera. Gain depends on the hero, even at maximum zoom.
	voice.volume_db=CUES[cue][1]+gain
	voice.pitch_scale=_variation.randf_range(.87,1.11) if cue==&"wolf" else _variation.randf_range(.976,1.024)
	voice.play()

func play(cue: StringName,level:=.0) -> bool:
	if cue==&"wolf" or not _ready_to_play(cue): return false
	var step:=cue in STEPS
	if step and _voices.size()>=LIMIT and _voices.all(func(v): return v.playing): return false
	var voice := _acquire()
	voice.stream = _cache[cue]
	voice.volume_db = CUES[cue][1]+level
	voice.pitch_scale = _variation.randf_range(.88,1.12) if step else _variation.randf_range(.966, 1.034)
	voice.play()
	return true

func _acquire() -> AudioStreamPlayer:
	# Keep the voices in start order. Reuse idle players before stealing a tail.
	for i in _voices.size():
		if not _voices[i].playing:
			var idle := _voices[i]
			_voices.remove_at(i)
			_voices.append(idle)
			return idle
	var player: AudioStreamPlayer
	if _voices.size() < LIMIT:
		player = AudioStreamPlayer.new()
		add_child(player)
	else:
		player = _voices.pop_front()
		player.stop()
	_voices.append(player)
	return player
