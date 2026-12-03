class_name PoseTransitions
extends RefCounted

const DIRECTORY := "res://assets/fighters/pose-transitions/"
static var enabled := true
static var catalogs: Dictionary = {}
static var idle_textures: Dictionary = {}

static func catalog(character: int) -> Dictionary:
	if not catalogs.has(character):
		catalogs[character] = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY+"%d.json"%character))
	return catalogs[character]

static func asset_paths(character: int) -> Array[String]:
	var paths: Array[String] = []
	for frame: Array in catalog(character).frames:
		var path := DIRECTORY + "%d-%d.webp" % [character, int(frame[0])]
		if path not in paths:
			paths.append(path)
	return paths

static func idle_key(loop: Dictionary, ticks: int) -> Array:
	var t := maxi(0,ticks)%int(loop.period)
	for i in range(loop.keys.size()-1,-1,-1):
		if int(loop.keys[i][0])<=t: return loop.keys[i]
	return loop.keys[0]

static func rescale_layers(sprite: Sprite2D, old_scale: float) -> void:
	var ratio := old_scale / sprite.scale.y
	if is_equal_approx(ratio,1.0): return
	for child in sprite.get_children():
		if child is Sprite2D and child.visible:
			child.position *= ratio
			child.scale *= ratio

static func drawing(character: int, key: int) -> AtlasTexture:
	var identity := "%d/%d"%[character,key]
	if not idle_textures.has(identity):
		var frame: Array = catalog(character).frames[key]
		var atlas := AtlasTexture.new()
		atlas.atlas = load(DIRECTORY+"%d-%d.webp"%[character,int(frame[0])])
		atlas.region = Rect2(frame[1],frame[2],frame[3],frame[4])
		atlas.filter_clip = true
		idle_textures[identity] = atlas
	return idle_textures[identity]

static func hover_lift(loop: Dictionary, ticks: int) -> float:
	var phase := float(maxi(ticks,0)%int(loop.period))/float(loop.period)
	return float(loop.hover_height)*(.5-.5*cos(TAU*phase))

static func idle(sprite: Sprite2D, character: int, mode: String, ticks: int, world_scale: float, facing: int, break_tick: int = -1) -> void:
	if not enabled: return
	var data := catalog(character)
	var loop: Dictionary = data.idle_break if break_tick >= 0 else data.idle[mode]
	var clock := break_tick if break_tick >= 0 else ticks
	var key := int(idle_key(loop,clock)[1])
	var frame: Array = data.frames[key]
	var old_scale := sprite.scale.y
	sprite.texture = drawing(character,key)
	sprite.offset = -Vector2(frame[5],frame[6])
	if loop.has("hover_height"):
		# The sole skims the floor at the loop seam. Lift the registered ink
		# in world units, with the combat root and ground vapor still at floor level.
		sprite.offset.y -= hover_lift(loop,clock)*float(data.scale)
	sprite.scale = Vector2(facing,1)*world_scale/float(data.scale)
	rescale_layers(sprite,old_scale)
	sprite.set_meta("idle_cel",key)

static func rest_mode(f: Dictionary, phase: String, pose: int) -> String:
	if int(f.y)!=0 or int(f.vx)!=0 or int(f.prejumpTime)>0 or int(f.landingTime)>0 or int(f.dashTicks)>0: return ""
	if phase=="crouch_idle" or (phase=="active" and pose==11 and int(f.raw)&4): return "crouch"
	if int(f.character)==3 and int(f.stance)!=0 and phase=="approved_attack_art" and pose>=40 and pose<=47: return "roll"
	if phase in ["idle","ready"]: return "stand"
	return ""

static func authored_age(model: CombatModel, character: int, slot: int, clip: Dictionary, age: int) -> int:
	var base := (character*CombatModel.MOVE_IDS.size()+slot)*CombatModel.FIELDS.size()
	if int(clip.art)!=model.config[base+CombatModel.FIELDS.find("artPose")]: return -1
	var start := maxi(1,model.config[base+CombatModel.FIELDS.find("startup")])
	var active := maxi(1,model.config[base+CombatModel.FIELDS.find("active")])
	var recover := maxi(1,model.config[base+CombatModel.FIELDS.find("recovery")])
	if age<start: return age*int(clip.timing[0])/start
	if age<start+active: return int(clip.timing[0])+(age-start)*int(clip.timing[1])/active
	return int(clip.timing[0])+int(clip.timing[1])+(age-start-active)*int(clip.timing[2])/recover

static func prepare(sprite: Sprite2D, model: CombatModel, f: Dictionary, world_scale: float, travel: bool, gait: Dictionary) -> void:
	sprite.set_meta("idle_cel",-1)
	sprite.set_meta("bridge_cel",-1)
	if not enabled or travel or int(f.stun)>0 or int(f.reaction)!=0 or int(f.faultless)!=0 or int(f.variant)!=0: return
	if int(f.guarding)!=0 and int(f.blockReaction)>0: return
	if str(sprite.get_meta("reaction_family",""))!="": return
	if str(sprite.get_meta("grab_role",""))!="" or str(sprite.get_meta("super_role",""))=="receiver": return
	var character := int(f.character)
	var phase := str(sprite.get_meta("phase"))
	var pose := int(sprite.get_meta("pose"))
	var slot := int(f.move)
	var cue: Dictionary = sprite.get_meta("super_animation",{})
	if not cue.is_empty():
		if str(cue.stage)=="paired": return
		slot=int(cue.slot)
	var age := int(f.age)
	var mode := rest_mode(f,phase,pose)
	if slot<0:
		if int(f.pairRecovery)>0: return
		if not mode.is_empty() and sprite.get_meta("movement_beat","")=="":
			var tick := int(gait.get("quiet_tick", 0)) if mode == "stand" else int(f.idleTime)
			var gesture := int(gait.get("break_tick", -1)) if mode == "stand" else -1
			idle(sprite,character,mode,tick,world_scale,int(f.facing),gesture)
		return
	var data := catalog(character)
	var clip: Dictionary = data.clips.get(str(slot),{})
	if clip.is_empty(): return
	var t := authored_age(model,character,slot,clip,age)
	if t<0: return
	var facing := int(cue.get("facing",f.facing))
	mode = "air" if int(f.y)>0 else "roll" if character==3 and int(f.stance)!=0 else "crouch" if int(f.raw)&4 else "stand"
	if t<int(clip.timing[0]) and str(clip.default) in ["crouch","roll"]: mode=str(clip.default)
	if not clip.modes.has(mode):
		# An aerial action can be interrupted by landing. Let the movement system select the landing.
		if mode!="air" and str(clip.default)=="air":
			if not clip.modes.has("landed"): return
			mode="landed"
		else:
			mode=str(clip.default)
	var track: Dictionary = clip.modes[mode]
	if str(cue.get("stage",""))=="connected":
		track=clip.get("connected",{})
		t=int(cue.tick)
	var record: Array = track.get(str(t),[])
	if record.is_empty():
		if mode=="landed": return
		var rest := rest_mode(f,phase,pose)
		if phase=="stance" and character==3 and int(f.stance)!=0: rest="roll"
		var duration := int(clip.timing[0])+int(clip.timing[1])+int(clip.timing[2])
		if not rest.is_empty() and phase!="approved_attack_art" and cue.is_empty() and t>=int(clip.timing[0])+int(clip.timing[1])+4:
			idle(sprite,character,rest,0,world_scale,facing)
		return
	var pose_key := "%s:%d"%[phase,pose]
	var expected: Variant = record[0]
	if expected is Array:
		if pose_key not in expected: return
	elif expected != pose_key: return
	if record[2] and gait.get("chained",false): return
	sprite.set_meta("bridge_cel",int(record[1]))

static func finish(sprite: Sprite2D, character: int, world_scale: float) -> void:
	var id := int(sprite.get_meta("bridge_cel",-1))
	var brush := sprite.material as ShaderMaterial
	if id<0:
		if brush: brush.set_shader_parameter("bridge_enabled",false)
		return
	var data := catalog(character)
	if not brush:
		if sprite.has_meta("passing_material"):
			brush=sprite.get_meta("passing_material") as ShaderMaterial
		if not brush:
			brush=ShaderMaterial.new()
			brush.shader=AttackMotion.WEIGHT
			sprite.set_meta("passing_material",brush)
		var atlas := sprite.texture as AtlasTexture
		var area := atlas.region
		var dims := atlas.atlas.get_size()
		brush.set_shader_parameter("atlas_bounds",Vector4(area.position.x/dims.x,area.position.y/dims.y,area.end.x/dims.x,area.end.y/dims.y))
		brush.set_shader_parameter("units",absf(sprite.scale.y)/world_scale)
		brush.set_shader_parameter("body_shift",Vector3.ZERO)
		sprite.material=brush
	var frame: Array = data.frames[id]
	var source := drawing(character,id)
	var region := source.region
	var dims := source.atlas.get_size()
	var units := float(data.scale)
	# Swap the displayed drawing on the native pose root, preserving the origin
	# used by grip/weapon layers and the collision author's texture coordinates.
	brush.set_shader_parameter("bridge_enabled",true)
	brush.set_shader_parameter("bridge_art",source.atlas)
	brush.set_shader_parameter("bridge_uv",Vector4(region.position.x/dims.x,region.position.y/dims.y,region.end.x/dims.x,region.end.y/dims.y))
	brush.set_shader_parameter("bridge_world",Vector4(-float(frame[5])/units,-float(frame[6])/units,region.size.x/units,region.size.y/units))
