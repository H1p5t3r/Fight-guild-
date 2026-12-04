class_name RoundVictory
extends RefCounted

const DATA := "res://data/round_victories.json"
const DIRECTORY := "res://assets/fighters/victories/"
const FALL := 1
const LANDED := 2
const PERFORMING := 3

const PROP_SOUNDS := ["rim", "vial", "tap", "slide"]

static var library: Dictionary = {}
static var textures: Dictionary = {}

static func clips(character: int) -> Array:
	if library.is_empty():
		library = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return library.fighters[CombatModel.CHARACTERS[character].to_lower()]

static func asset_paths(character: int) -> Array[String]:
	var paths: Array[String] = []
	for clip: Dictionary in clips(character):
		paths.append(DIRECTORY + str(clip.file))
	return paths

static func foley(core: FightCore) -> Dictionary:
	if core.read_value(-1, 39) != PERFORMING: return {}
	var side := core.read_value(-1, 3)
	var character := core.read_value(side, 13)
	var clip: Dictionary = clips(character)[core.read_value(-1, 42)]
	var cue: Array = clip.foley.get(str(core.read_value(-1, 40)), [])
	if cue.is_empty(): return {}
	var file := str(cue[0]) + ".wav"
	if cue[0] in PROP_SOUNDS: file = "../victories/" + file
	return {"kind":13, "actor":side, "character":character, "move":-1, "serial":core.read_value(-1, 0),
		"victory_sound":file, "gain":cue[1], "pitch":cue[2]}

static func drawing(clip: Dictionary, key: int) -> AtlasTexture:
	var file := str(clip.file)
	if not textures.has(file):
		var page := load(DIRECTORY + file) as Texture2D
		var drawings: Array[AtlasTexture] = []
		for rect: Array in clip.frames:
			var region := AtlasTexture.new()
			region.atlas = page
			region.region = Rect2(rect[0], rect[1], rect[2], rect[3])
			region.filter_clip = true
			drawings.append(region)
		textures[file] = drawings
	return textures[file][key]

static func key_at(clip: Dictionary, tick: int) -> int:
	var starts: Array = clip.starts
	return maxi(0, starts.bsearch(tick, false) - 1)

static func lift_at(character: int, take: int, tick: int, clip: Dictionary) -> float:
	if character == 2:
		return 6.0 + 1.6 * sin(TAU * tick / 83.0)
	if character == 4 and take == 1:
		var off := int(clip.starts[4]) - 2
		var land := int(clip.starts[5])
		var t := clampf(float(tick - off) / (land - off), 0.0, 1.0)
		return 4.0 * t * (1.0 - t) * 25.0
	return 0.0

static func apply(sprite: Sprite2D, fighter: Dictionary, take: int, tick: int, world_scale: float) -> void:
	var character := int(fighter.character)
	var clip: Dictionary = clips(character)[take]
	var key := key_at(clip, tick)
	var rect: Array = clip.frames[key]
	var scale := world_scale / float(clip.units)
	sprite.texture = drawing(clip, key)
	sprite.centered = false
	sprite.offset = -Vector2(rect[4], rect[5])
	sprite.scale = Vector2(scale * int(fighter.facing), scale)
	sprite.position.y -= lift_at(character, take, tick, clip) * world_scale
	sprite.set_meta("phase", "round_victory")
	sprite.set_meta("pose", key)
	sprite.set_meta("victory_title", clip.title)

static func fall(sprite: Sprite2D, fighter: Dictionary, tick: int, world_scale: float) -> void:
	if int(fighter.reaction) == 2:
		var phase := "knockdown" if int(fighter.knockdown) == 2 else "knockdown_back"
		FighterArt.apply(sprite, int(fighter.character), phase, 0, world_scale, int(fighter.facing))
		return
	var key := 1
	if int(fighter.vy) < 0:
		key = 4 if int(fighter.y) < 1600 else 3
	elif tick >= 4:
		key = 2
	FighterArt.apply(sprite, int(fighter.character), "wall_reel", key, world_scale, int(fighter.facing))
