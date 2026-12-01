class_name CombatImpacts
extends RefCounted

const DIRECTORY := "res://assets/effects/impact-v1/"
const ACCENTS_DIRECTORY := "res://assets/effects/impact-v2/"
const CONTACT_ATLAS := "../contact-ink/contacts.png"
const CONTACT_ROWS := ["blunt","cut","pierce","counter","block","faultless","guard_break"]
# Nominal tile height at each native attack level, in world pixels. Transparent
# space around the shared pivot accommodates dispersing ink without moving it.
const STRIKE_HEIGHTS := [64.0,78.0,96.0,119.0,136.0]
static var catalog: Dictionary = load_catalog()
static var textures := {}

static func load_catalog() -> Dictionary:
	var result: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "manifest.json"))
	var accents: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ACCENTS_DIRECTORY + "manifest.json"))
	for name in accents.families:
		var entry: Dictionary = accents.families[name].duplicate(true)
		entry.file = "../impact-v2/" + str(entry.file)
		result.families[name] = entry
	result.families["wall"] = result.families.blunt
	for row in CONTACT_ROWS.size():
		var frames := []
		for key in 4:
			frames.append({"region":[key*256,row*256,256,256],"pivot":[128,128]})
		result.families[CONTACT_ROWS[row]] = {"file":CONTACT_ATLAS,"frames":frames}
	return result

static func visible(cues: Array) -> Array:
	# A rapid follow-up replaces the old held body burst. Keep trades and wall
	# impacts independent; never discard the underlying audio/rollback events.
	var result := []
	var receivers := {}
	for i in range(cues.size() - 1, -1, -1):
		var cue: Dictionary = cues[i]
		if int(cue.kind) >= 1 and int(cue.kind) <= 7:
			var receiver := 1 - int(cue.actor)
			if receivers.has(receiver): continue
			receivers[receiver] = true
		result.push_front(cue)
	return result

static func family(cue: Dictionary) -> String:
	match int(cue.kind):
		2: return "block"
		5: return "guard_break"
		3: return "counter"
		6: return "faultless"
		7, 12: return "armor"
		10, 11: return "blunt"
	# Melee contact follows the striking surface, including knife jabs and the
	# dagger end of Shark's hook. Smoke's elemental releases and projectiles
	# retain the material carried by the original event.
	if int(cue.kind) in [1,4] and int(cue.character)!=2 and (int(cue.get("flags",0))&1)==0:
		var recipe := AttackMotion.recipe_for(int(cue.character),int(cue.move))
		var part: String = recipe.get("kind","")
		var finishes: Array = recipe.get("grab_surfaces", [])
		if part == "grip" and not finishes.is_empty():
			part = str(finishes.back().get("kind", part))
		if part == "hook": return "pierce"
		if part in ["knife","short_blade"]: return "cut"
		if part in ["boot","fist","head","staff","shield","hammer"]: return "blunt"
	var sound := CombatAudio.sound_for(cue).trim_prefix("hit_")
	return {"body": "blunt", "hammer": "blunt", "shield": "blunt", "stone": "blunt", "spear": "pierce"}.get(sound, sound)

static func drawing(cue: Dictionary) -> Dictionary:
	var kind := int(cue.kind)
	var age := int(cue.age)
	if kind not in [1,2,3,4,5,6,7,10,11,12] or age>=10: return {}
	var name := family(cue)
	var strength := clampi(int(cue.strength),0,4)
	var sheet: Dictionary = catalog.families[name]
	var tick := int(cue.get("screen_age",age))
	var key: int
	var extent: float
	var alpha: float
	var angle := 0.0
	if kind in [10,11]:
		# Wall cinematics retain their heavy dust drawings and action-clock timing.
		sheet = catalog.families.wall
		key = 0 if age<2 else 1 if age<5 else 2
		extent = 105.0 if kind==10 else 150.0
		alpha = .91 if key==0 else .78 if key==1 else .6*(10-age)/5.0
	else:
		var duration := 10+2*strength
		if name in ["counter","guard_break","faultless"]: duration+=3
		tick = maxi(tick,age*duration/10)
		if tick>=duration: return {}
		var fragment_tick := 5+strength/2
		key = 0 if tick<2 else 1 if tick<fragment_tick else 2 if tick<duration-4 else 3
		extent = STRIKE_HEIGHTS[strength]
		if name=="faultless": extent=maxf(103,extent*1.08)
		elif name=="block": extent=maxf(81,extent*.88)
		elif name=="counter": extent*=1.20
		elif name=="guard_break": extent=maxf(119,extent)
		if int(cue.move) == -1 and kind in [1, 2]: extent *= 0.61
		alpha = .98 if key<2 else .88 if key==2 else .70*float(duration-tick)/4.0
		if name in ["fire","gas","armor"]:
			# Preserve element identity and metal clashes using their painted cels.
			key=mini(key,2)
			extent*=.68 if name=="armor" else .78
		elif name in ["cut","blunt","pierce","counter"] and (int(cue.get("flags",0))&1)==0:
			var recipe := AttackMotion.recipe_for(int(cue.character),int(cue.move))
			var arc: String = recipe.get("arc", "")
			# Shark's crouching heavy sweeps the legs before the rising hook.
			if int(cue.character) == 4 and int(cue.move) == 7 and (int(cue.get("flags", 0)) & 6) == 2:
				arc = "low"
			angle = float({"rise":-.52,"drop":.58,"low":.13}.get(arc,0.0))
	var frame: Dictionary = sheet.frames[key]
	return {"file":sheet.file,"region":frame.region,"pivot":frame.pivot,
		"extent":extent,"alpha":alpha,"key":key,"family":name,"angle":angle,
		"facing":-int(cue.facing) if kind in [2,6] else int(cue.facing)}

static func impulse(cues: Array, reduced: bool) -> Vector2:
	if reduced: return Vector2.ZERO
	var best := Vector2.ZERO
	for cue in cues:
		var age := int(cue.get("screen_age", cue.age))
		if int(cue.kind) not in [1, 3, 4, 5, 10, 11] or age >= 4: continue
		var strength := 1.2 + float(cue.strength) * 0.95
		var value: float = [-1.0, -0.54, 0.18, 0.06][age]
		var offset := Vector2(float(cue.facing) * strength * value, -absf(value) * strength * 0.25)
		if offset.length_squared() > best.length_squared(): best = offset
	return best # A trade cannot sum two shakes into a large camera jump.

static func tint(player: int, cues: Array) -> Color:
	for cue in cues:
		if int(cue.actor) == player or int(cue.get("screen_age", cue.age)) >= 2: continue
		if int(cue.kind) in [1, 3, 4]: return Color(1.14, 1.07, 0.97)
		if int(cue.kind) in [2, 6]: return Color(0.98, 1.07, 1.13)
		if int(cue.kind) == 7: return Color(1.13, 1.06, 0.94)
	return Color.WHITE

static func accent(name: String, key: int, extent: float, alpha: float) -> Dictionary:
	var sheet: Dictionary = catalog.families[name]
	var frame: Dictionary = sheet.frames[clampi(key, 0, 2)]
	return {"file": sheet.file, "region": frame.region, "pivot": frame.pivot, "extent": extent, "alpha": alpha}

static func draw_sprite(canvas: CanvasItem, spec: Dictionary, point: Vector2, scale: float, facing: int, color := Color.WHITE, shadow := false) -> void:
	if not textures.has(spec.file): textures[spec.file] = load(DIRECTORY + str(spec.file))
	var region: Array = spec.region
	var pivot := Vector2(spec.pivot[0], spec.pivot[1])
	var factor := float(spec.extent) * scale / float(region[3])
	var size := Vector2(region[2], region[3]) * factor
	var rect := Rect2(-pivot * factor, size)
	canvas.draw_set_transform(point, float(spec.get("angle",0.0))*facing, Vector2(float(facing), 1.0))
	if shadow:
		canvas.draw_texture_rect_region(textures[spec.file], Rect2(rect.position + Vector2(1.5, 2.0) * scale, rect.size), Rect2(region[0], region[1], region[2], region[3]), Color(0.025, 0.035, 0.04, float(spec.alpha) * 0.50))
	color.a *= float(spec.alpha)
	canvas.draw_texture_rect_region(textures[spec.file], rect, Rect2(region[0], region[1], region[2], region[3]), color)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw(canvas: CanvasItem, cues: Array, project: Callable, scale: float) -> void:
	for cue in cues:
		var spec := drawing(cue)
		if spec.is_empty(): continue
		var point: Vector2 = project.call(Vector2(cue.x, cue.y))
		var painted := str(spec.file)!=CONTACT_ATLAS
		draw_sprite(canvas,spec,point,scale,int(spec.facing),Color.WHITE,painted)
		if spec.family in ["fire","gas","armor"]:
			var tick := int(cue.get("screen_age",cue.age))
			if tick<3:
				draw_sprite(canvas,accent("flash",0,18.0+3.5*int(cue.strength),.87-.22*tick),point,scale,int(cue.facing))

static func draw_releases(canvas: CanvasItem, cues: Array, project: Callable, scale: float) -> void:
	for cue in cues:
		var age := int(cue.age)
		if age >= 5 or int(cue.get("screen_age", age)) >= 8: continue
		var key := 0 if age == 0 else 1 if age < 3 else 2
		var point: Vector2 = project.call(Vector2(int(cue.x) + int(cue.facing) * 4200, cue.y))
		var tint: Color = FighterSelectPortrait.COLORS[int(cue.character)].lerp(Color.WHITE, 0.65)
		if int(cue.character) == 0: tint = Color("ffb16c")
		draw_sprite(canvas, accent("release", key, 38.0 + float(cue.strength) * 6, 0.55 * float(5 - age) / 5.0), point, scale, int(cue.facing), tint)
