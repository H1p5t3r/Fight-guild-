class_name AttackMotion
extends Node2D

const WEIGHT = preload("res://assets/fighters/attack-weight.gdshader")
# Upper arm, forearm, grip, shaft or shin, distal striking surface.
const SKIN := ["b77b59","8e563f","d69a68","925e46","e3ad83"]
const MATERIALS := {
	"fist": SKIN, "grip": SKIN,
	"boot": ["74636b","594953","89674f","654b3d","423439"],
	"shield": ["af7357","8c5e44","a4895c","59535b","9b8b70"],
	"hammer": ["b18570","635150","856850","ada2a3","d8cbca"],
	"staff": ["c38956","925d40","674332","ae783c","dfa84f"],
	"knife": ["cb9277","96553f","754e42","aaa6a9","e7dfd7"],
	"hook": ["b57956","79583e","b79772","885737","c0b8c0"],
	"short_blade": ["b57b59","885b43","7b5746","a7a0a7","dad6d8"]}
# Each pose stores the tip and, where traced, the elbow or hip in facing-right world units.
# Marks are offsets from first active. The end is the last inked tick before a clean hold.
const HEAD := ["91422d","bb6839","e6af50","f4c66a","ebac78"]
static var profiles: Dictionary
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var triangles := PackedInt32Array()
var brush := ShaderMaterial.new()

static func recipe_for(character: int, slot: int) -> Dictionary:
	if profiles.is_empty(): profiles = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fighters/swing-motion.json"))
	return profiles.get(str(character),{}).get(str(slot),{})

static func striking_surface(character: int, slot: int) -> String:
	var recipe := recipe_for(character, slot)
	var part := str(recipe.get("kind", ""))
	var finishes: Array = recipe.get("grab_surfaces", [])
	if part == "grip" and not finishes.is_empty():
		return str(finishes.back().get("kind", part))
	return part

static func update(sprite: Sprite2D, model: CombatModel, state: Dictionary, player: int, world_scale: float, travel: bool) -> void:
	var layer := sprite.get_node_or_null("SwingInk") as AttackMotion
	var f: Dictionary = state.players[player]
	var slot := int(f.move)
	var cue: Dictionary = {} if travel else sprite.get_meta("super_animation", {})
	var grab: Dictionary = {}
	var role := str(sprite.get_meta("grab_role",""))
	var pair := int(state.pairKind) > 0
	var owns_pair := pair and int(state.pairOwner) == player
	if not travel and role == "owner":
		grab = CombatGrabs.capture(model,state)
	elif owns_pair and int(state.pairKind) == 3:
		grab = {"slot":state.pairMove,"tick":state.pairClock,"total":state.pairTicks,"kind":3}
	if not grab.is_empty(): slot = int(grab.slot)
	if not cue.is_empty(): slot = int(cue.slot)
	var performing := not grab.is_empty() or owns_pair or (int(f.stun) == 0 and int(f.reaction) == 0)
	var live := not travel and slot >= 0 and performing and int(f.faultless) == 0
	var recipe := recipe_for(int(f.character),slot) if live else {}
	if recipe.is_empty() or recipe.get("baked",false) or (pair and not owns_pair) or role=="receiver" or str(sprite.get_meta("super_role",""))=="receiver":
		if layer != null: layer.hide()
		sprite.material = null
		return
	if layer == null:
		layer = AttackMotion.new()
		layer.name = "SwingInk"
		layer.brush.shader = WEIGHT
		sprite.add_child(layer)
	layer.show()
	layer.present(sprite, model, f, recipe, cue, grab, slot, world_scale)

func present(sprite: Sprite2D, model: CombatModel, f: Dictionary, r: Dictionary, cue: Dictionary, grab: Dictionary, slot: int, world_scale: float) -> void:
	var base := (int(f.character) * CombatModel.MOVE_IDS.size() + slot) * CombatModel.FIELDS.size()
	var startup := maxi(1,model.config[base+CombatModel.FIELDS.find("startup")])
	var active := maxi(1,model.config[base+CombatModel.FIELDS.find("active")])
	if r.has("art") and int(r.art) != model.config[base+CombatModel.FIELDS.find("artPose")]:
		sprite.material = null
		hide()
		return
	var age := int(f.age)
	if int(f.variant)!=0:
		startup = maxi(1,model.config[base+CombatModel.FIELDS.find("variantStartup")])
		active = maxi(1,model.config[base+CombatModel.FIELDS.find("variantActive")])
	if int(f.guardButton)!=0 and model.config[base+CombatModel.FIELDS.find("actionType")]==5:
		startup=maxi(startup,age+2)
	var distance := age - startup
	var mark := 0
	var ordinary := cue.is_empty() and grab.is_empty()
	if ordinary and int(f.variant)==0:
		for offset in r.get("marks",[]):
			if distance >= int(offset): mark = int(offset)
		distance -= mark
	var contact: Dictionary = r.get("contacts",{}).get(str(mark),{})
	var last_ink := int(contact.get("end",2))
	var weight := float(r.weight)
	var shift := Vector3.ZERO
	if distance < 0:
		var load_amount := 0.35 if age < 2 else 0.80 if age < startup/2 else 1.0
		shift = Vector3(-4.2,-5.5,4.5)*load_amount
	else:
		var brake := distance - maxi(last_ink+1,active)
		var settle := 1.0 if brake <= 0 else 0.55 if brake <= 2 else 0.20 if brake <= 4 else 0.0
		shift = Vector3(4.0,5.3,-2.7 if r.arc=="rise" else 1.6)*settle
	# Do not displace the contact surface during paired collar registration.
	match str(r.arc):
		"low": shift.y *= .72; shift.z *= 1.55
		"rise": shift.z *= 1.35
		"drop": shift.y *= 1.24
		"wheel": shift.x *= .82; shift.y *= 1.32
	if int(f.character)==0: shift.x *= 1.22
	if not ordinary: shift = Vector3.ZERO
	shift *= weight
	var units := absf(sprite.scale.y)/world_scale
	var texture := sprite.texture as AtlasTexture
	if texture == null: hide(); sprite.material=null; return
	var atlas_size := texture.atlas.get_size()
	var region := texture.region
	brush.set_shader_parameter("atlas_bounds",Vector4(region.position.x/atlas_size.x,region.position.y/atlas_size.y,region.end.x/atlas_size.x,region.end.y/atlas_size.y))
	brush.set_shader_parameter("units",units)
	brush.set_shader_parameter("body_shift",shift)
	var pose := "%s/%s" % [sprite.get_meta("phase",""),sprite.get_meta("pose",-1)]
	var point: Array = r.poses.get(pose,r.tip)
	var tip := Vector2(point[0],point[1])
	var pin := 1.0 if distance>=0 else 0.0
	brush.set_shader_parameter("strike_tip",tip)
	brush.set_shader_parameter("tip_pin",pin)
	sprite.material = brush
	scale = Vector2.ONE / units
	vertices.clear()
	colors.clear()
	triangles.clear()
	var character := int(f.character)
	var beat: Dictionary = {}
	if not cue.is_empty():
		beat = super_beat(r,cue,active)
	elif not grab.is_empty():
		beat = grab_beat(sprite,r,grab,character)
	elif distance >= 0 and distance <= last_ink and r.kind!="movement":
		var points: Array = r.get("surface",[])
		if not points.is_empty():
			var baseline: Array = r.poses.get(r.surface_pose,r.tip)
			var delta := tip - Vector2(baseline[0],baseline[1])
			if character==4 and point.size()>=4:
				# Shark has elbow and tip registration for each drawing, including
				# inverted dives and the low-to-high transition in his crouching heavy.
				var joint := Vector2(point[2],point[3])
				var wrist := joint.lerp(tip,.56)
				points = [joint.x,joint.y,wrist.x,wrist.y,tip.x,tip.y]
				delta = Vector2.ZERO
			if r.get("trace",{}).has(pose):
				points = r.trace[pose]
				delta = Vector2.ZERO
			var history := Vector2.ZERO
			if contact.has("from"):
				var past: Array = contact["from"]
				history = Vector2(past[0],past[1])-tip
			var shape := "low" if character==4 and slot==7 and mark==0 else str(r.arc)
			beat = {"points":points,"kind":r.kind,"arc":shape,"offset":delta,"history":history,
				"swatches":r.get("swatches",[]),"strength":1.0-.38*float(distance)/maxi(1,last_ink)}
	if ordinary and r.kind in ["hammer","shield","knife"] and r.has("surface"):
		var effect := sprite.get_node_or_null("AttackEffect") as Sprite2D
		if effect and effect.visible:
			# These sheets contain both powered sweeps and non-strike dust.
			# Keep the move's reach accent on the live sweep and clear it on the hold.
			var frame: Dictionary = FighterArt.sheet(character,str(sprite.get_meta("phase"))).frames[int(sprite.get_meta("pose"))]
			var fx: Dictionary = frame.get("effect",{})
			if fx.get("sheet","") in ["hammer_fx","shield_fx","knife_fx","sweep_fx"] and not fx.get("behind",false):
				effect.visible = not beat.is_empty()
				effect.modulate.a *= .58
	if not beat.is_empty():
		paint_surface(beat,character,weight)
		if beat.has("second"): paint_surface(beat.second,character,weight)
	queue_redraw()

# Use the authored exposure clock. When the follow-through is a separate drawing,
# it can have a separate traced surface and a separate clean endpoint.
static func super_beat(r: Dictionary, cue: Dictionary, active: int) -> Dictionary:
	var pose := int(cue.pose)
	var surfaces: Dictionary = r.get("super_surfaces",{})
	var surface: Dictionary = surfaces.get(str(pose),{})
	if surface.is_empty(): return {}
	var tick := int(cue.tick)
	var start := 0
	var end := active
	var keys: Array = []
	match str(cue.stage):
		"paired","connected":
			keys = cue.spec[cue.stage]
			end = int(cue.spec.pair_ticks) if cue.stage=="paired" else int(cue.spec.owner_recovery)
		"active": keys = cue.spec.get("active_keys",[])
		"cast":
			if pose!=int(cue.spec.active_pose): return {}
		_: return {}
	for key in keys:
		if int(key[0]) > tick:
			end = int(key[0])
			break
		start = int(key[0])
	# One-tick passing drawings connect to the next key; a held drawing lands clean.
	if tick-start >= mini(2,maxi(1,end-start-1)): return {}
	var result := surface.duplicate()
	var previous_pose := SuperAnimation.exposure(keys,maxi(0,start-1)) if start>0 and not keys.is_empty() else 0
	var past: Array = r.poses.get("%s/%d"%[cue.spec.phase,previous_pose],[])
	if past.size()>=2:
		result.history = Vector2(past[0],past[1])-Vector2(surface.points[4],surface.points[5])
	return result

static func grab_beat(sprite: Sprite2D, r: Dictionary, grab: Dictionary, character: int) -> Dictionary:
	var tick := int(grab.tick)
	var total := int(grab.total)
	for hit in r.get("grab_surfaces",[]):
		var start := int(hit.tick)
		if start<0: start+=total
		if tick<start or tick>start+1 or tick>=total-1: continue
		if int(sprite.get_meta("pose",-1))!=int(hit.pose): continue
		# The two-tick knife cuts land on their second, clean exposure.
		if character==5 and int(grab.slot) in [45,46] and tick!=start: continue
		return hit
	# The paired collar atlas replaces both silhouettes. Its landmarks register
	# the actual visible hand, even when the native attack-pose metadata differs.
	if int(grab.kind) in [3,6,7] or total<3: return {}
	var key := int(sprite.get_meta("grab_key",-1))
	var release := total-8
	if not ((key==0 and tick in [0,1]) or (key==2 and tick==release)): return {}
	if character==5 and int(grab.slot) in [45,46] and key==2: return {}
	if character==3 and int(grab.slot)==40 and key==2: return {}
	var frame := CombatGrabs.frame_for(character,key)
	var previous := CombatGrabs.frame_for(character,maxi(0,key-1))
	if character==4 and int(grab.slot) in [23,24]:
		var ids: Array = FighterArt.catalog().fighters[4].throw_presentation[str(grab.slot)]
		var frames: Array = FighterArt.sheet(4,"full_body_attacks").frames
		frame=frames[int(ids[key])]
		previous=frames[int(ids[maxi(0,key-1)])]
	var hand := collar_point(frame)
	var past := collar_point(previous)
	var axis := (hand-past).normalized() if hand.distance_to(past)>5.0 else Vector2(.96,-.25)
	var wrist := hand-axis*9.0
	var elbow := hand-axis*26.0
	return {"kind":"grip","arc":"drive","points":[elbow.x,elbow.y,wrist.x,wrist.y,hand.x,hand.y],
		"history":past-hand,"strength":.75}

static func collar_point(frame: Dictionary) -> Vector2:
	return (Vector2(frame.contact[0],frame.contact[1])-Vector2(frame.pivot[0],frame.pivot[1]))*150.0/float(frame.body_height)

func paint_surface(beat: Dictionary, character: int, weight: float) -> void:
	var points: Array = beat.points
	var offset: Vector2 = beat.get("offset",Vector2.ZERO)
	var root := Vector2(points[0],points[1])+offset
	var grip := Vector2(points[2],points[3])+offset
	var tip := Vector2(points[4],points[5])+offset
	var kind := str(beat.kind)
	var palette: Array = HEAD if kind=="head" else MATERIALS[kind]
	if character==3 and kind in ["grip","fist"]: palette=["c99061","dbab7c","ad7654","704b39","56372c"]
	if character==2 and kind in ["grip","fist"]: palette=["493733","71553a","b59a62","5c4a3f","876d52"]
	if character==1 and kind in ["grip","fist","hammer"]: palette=["b6a6a0","746c71","59463b","78604c","b9aab0"] if kind=="hammer" else ["b6a6a0","898087","615555","544746","493d3e"]
	if character==5 and kind=="boot": palette=["854745","9e5547","684539","4e3939","60413b"]
	if character==5 and kind=="knife": palette=["c79479","e2b998","834f3f","a9a2a1","e5ded5"]
	if kind=="staff": palette=["c38b63","b89a7b","e2d5af","957341","e3b45d"]
	var swatches: Array = beat.get("swatches",[])
	if swatches.size()==5:
		palette=palette.duplicate()
		for i in 5:
			if swatches[i]!="": palette[i]=swatches[i]
	var power := clampf(weight*float(beat.get("strength",1.0)),.32,1.4)
	stroke(root,grip,tip,str(beat.arc),power,palette,beat.get("history",Vector2.ZERO),kind)

func stroke(root: Vector2, grip: Vector2, tip: Vector2, arc: String, power: float, palette: Array, history: Vector2, kind: String) -> void:
	var axis := tip-root
	if axis.length_squared()<4.0: return
	var limb := kind in ["fist","grip","boot","head"]
	var vertical := float({"rise":31,"drop":-37,"wheel":-36,"low":-16,"drive":-8}[arc])
	var trail := Vector2(-axis.length()*.72,vertical)
	if history.length()>8.0:
		trail = trail.lerp(history.limit_length(105),.78)
	trail = trail.limit_length(38 if limb else 91)*power
	var tangent := axis.normalized()
	var normal := Vector2(-tangent.y,tangent.x)
	var chord_height := trail.dot(normal)
	var curvature := clampf(axis.length()*.22,6.5,23.0)*power
	if arc=="drive": curvature *= .50
	var side := signf(chord_height) if absf(chord_height)>4.0 else signf(vertical)
	var boundaries := [0.0,.28,.50,.65,.84,1.0]
	var joint := .50
	if kind in ["hammer","shield","hook","staff","short_blade","knife"]:
		boundaries=[0.0,.16,.30,.39,.78,1.0]
		joint=.30
		if kind in ["hammer","shield"]: boundaries[4]=.65
	for i in 5:
		var shade := Color.from_string(palette[i],Color.WHITE)
		var start := float(boundaries[i])
		var end := float(boundaries[i+1])
		var offset := vertices.size()
		for k in 15:
			var t := float(k)/14.0
			var taper := smoothstep(.38,1.0,t)
			for u in [start,end]:
				var along := lerpf(float(u),.72+.06*float(u),taper)
				var edge := root.lerp(grip,along/joint) if along<joint else grip.lerp(tip,(along-joint)/(1.0-joint))
				# Leave a small strip of the solid leading edge visible over the ink.
				var swept := .035+.965*t
				var p := edge + trail*swept*(.26+.74*along)
				p += normal*side*curvature*sin(swept*PI)*(.18+.82*along)
				vertices.append(p)
				colors.append(shade)
		for k in 14:
			var a := offset+2*k
			triangles.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))

func _draw() -> void:
	if vertices.is_empty(): return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,vertices,colors)
