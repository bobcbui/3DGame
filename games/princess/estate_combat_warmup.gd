extends SubViewport
## Compatibility compiles the spatial shader on its first draw, not on preload.
## Prime a few per loading frame. Never draw test geometry into the player's
## world (or trigger the effects, hit tests, timers and sounds attached to it).
const PER_FRAME:=2
const Slot:=preload("res://games/princess/estate_skill_slot.gd")
const Audio:=preload("res://games/princess/estate_combat_audio.gd")
const BATCHED:=[
	preload("res://games/princess/assets/estate_skyfall.gdshader"),
	preload("res://games/princess/assets/estate_frost.gdshader"),
	preload("res://games/princess/assets/estate_chain_arc.gdshader"),
]
const SINGLE:=[
	preload("res://games/princess/assets/fauna/wild_surface.gdshader"),
	preload("res://games/princess/assets/estate_danger.gdshader"),
	preload("res://games/princess/assets/estate_vault_warning.gdshader"),
	preload("res://games/princess/assets/estate_evade_wind.gdshader"),
	preload("res://games/princess/assets/estate_skill_disc.gdshader"),
	preload("res://games/princess/assets/estate_ranged_impact.gdshader"),
	preload("res://games/princess/assets/estate_spell_fire.gdshader"),
	preload("res://games/princess/assets/estate_sigil.gdshader"),
	preload("res://games/princess/assets/estate_star_rise.gdshader"),
	preload("res://games/princess/assets/estate_blade_trail.gdshader"),
	preload("res://games/princess/assets/estate_blade_impact.gdshader"),
	preload("res://games/princess/assets/estate_farewell.gdshader"),
	preload("res://games/princess/assets/estate_vault_burst.gdshader"),
	preload("res://games/princess/assets/estate_moon_claw.gdshader"),
	preload("res://games/princess/assets/estate_fox_petals.gdshader"),
	preload("res://games/princess/assets/estate_turtle_tide.gdshader"),
	preload("res://games/princess/assets/estate_pond_water.gdshader"),
	preload("res://games/princess/assets/estate_parasol_gills.gdshader"),
	preload("res://games/princess/assets/estate_parasol_seed.gdshader"),
	preload("res://games/princess/assets/estate_parasol_puff.gdshader"),
	preload("res://games/princess/assets/estate_star_seed.gdshader"),
	preload("res://games/princess/assets/estate_spore_bloom.gdshader"),
	preload("res://games/princess/assets/estate_frost_gust.gdshader"),
	preload("res://games/princess/assets/estate_ward.gdshader"),
]
static var _primed:=false
static var _ribbons:Array[StandardMaterial3D]=[]
var _cues:=Audio.CUES.keys()
var _icons:Array[Vector2i]=[]
var _pending:Array[Material]=[]
var _surfaces:Array[GeometryInstance3D]=[]

static func begin(game) -> void:
	if _primed or DisplayServer.get_name()=="headless": return
	var stage:=new()
	stage.name="CombatShaderWarmup"
	stage.size=Vector2i(8,8)
	stage.own_world_3d=true
	stage.msaa_3d=game.viewport.msaa_3d
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for weapon in Slot.SETS.size():
		for skill:int in game.combat.bar_order:
			if weapon>0 and skill>=5 and skill<10: continue
			stage._icons.append(Vector2i(weapon,skill))
	game.add_child(stage)

func _ready() -> void:
	var viewer:=Camera3D.new()
	viewer.position.z=2.
	# The outdoor fog variant differs from the unlit preview renderer.
	viewer.environment=Environment.new()
	viewer.environment.fog_enabled=true
	add_child(viewer)
	add_child(DirectionalLight3D.new())
	var sample:=QuadMesh.new()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=sample
	batch.instance_count=1
	batch.set_instance_transform(0,Transform3D.IDENTITY)
	for i in PER_FRAME:
		var group:=MultiMeshInstance3D.new()
		group.multimesh=batch
		var single:=MeshInstance3D.new()
		single.mesh=sample
		_surfaces.append_array([single,group])
	for node in _surfaces:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	# Retain the two StandardMaterial variants used by the target markers,
	# projectile ribbon and glow. Their generated shaders die with the last user.
	if _ribbons.is_empty():
		for glow in [false,true]:
			var base:=StandardMaterial3D.new()
			base.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			base.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			base.cull_mode=BaseMaterial3D.CULL_DISABLED
			base.vertex_color_use_as_albedo=true
			base.emission_enabled=glow
			_ribbons.append(base)
	_pending.append_array(_ribbons)
	for shader:Shader in SINGLE+BATCHED:
		var paint:=ShaderMaterial.new()
		paint.shader=shader
		_pending.append(paint)
	_advance()

func _advance() -> void:
	if _pending.is_empty() and _icons.is_empty() and _cues.is_empty():
		_primed=true
		queue_free()
		return
	# Keep sounds in the resource cache, separate from the live audio
	# player's per-cue bookkeeping. This never claims a voice or a cooldown.
	for i in mini(3,_cues.size()):
		Audio.clip_for(_cues.pop_front())
	for i in mini(2,_icons.size()):
		var icon:=_icons.pop_front() as Vector2i
		Slot.icon_for(icon.x,icon.y)
	for node in _surfaces: node.hide()
	for i in mini(PER_FRAME,_pending.size()):
		var grouped:=_pending.size()<=BATCHED.size()
		var view:=_surfaces[2*i+int(grouped)]
		view.material_override=_pending.pop_front()
		view.show()
	RenderingServer.frame_post_draw.connect(_advance,CONNECT_ONE_SHOT)
