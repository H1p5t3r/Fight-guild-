extends SceneTree
## Input-driven local match footage. Only the starting meter, stage and spacing are staged.
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Ground := Mirror.Ground
const ORDER := [KEY_1,KEY_4,KEY_1]
var match_scene: Mirror
var chapter := -1
var tick := 0
var note: Label
var slots: Array = []
var returned: Array = []
var previous := {}
var dive := false
var jumped := false
var struck := false
var last_block := false
var hold := 0
var step_from := -1.0
var stepped := false

func _initialize() -> void: setup.call_deferred()

func setup() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=root.size
	next()
	physics_frame.connect(advance)

func key(code: Key, held := true) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=held
	match_scene._input(e)

func tap(code: Key) -> void:
	key(code)
	key(code,false)

func motion(owner: int, forward: bool) -> void:
	var down:=KEY_DOWN if owner==0 else KEY_S
	var direction:=KEY_RIGHT if owner==0 else KEY_A
	if not forward: direction=KEY_LEFT if owner==0 else KEY_D
	for i in 2:
		key(down)
		key(direction)
		key(down,false)
		if i==0: key(direction,false)
	tap((KEY_L if owner==0 else KEY_G) if forward else (KEY_I if owner==0 else KEY_H))
	key(direction,false)

func set_note(title: String, subtitle: String) -> void:
	note.text=title+"\n"+subtitle

func next() -> void:
	if chapter>=0:
		print("Chapter ",chapter," at ",tick," · ",slots," · vault ",dive," · returns ",returned)
		var ok := struck
		if chapter==0: ok = dive and jumped and slots==["daggers","broadsword","daggers"] and returned==["daggers","broadsword"]
		if chapter==1: ok = stepped and last_block and slots.count("broadsword")==4 and not dive and returned==["broadsword"]
		if not ok:
			printerr("The recorded match missed its cue")
			quit(1)
			return
		root.remove_child(match_scene)
		match_scene.free()
	chapter+=1
	if chapter==3:
		print("Three match chapters verified")
		quit()
		return
	tick=0
	dive=false
	jumped=false
	struck=false
	last_block=false
	hold=0
	step_from=-1
	stepped=false
	slots.clear()
	returned.clear()
	previous.clear()
	match_scene=Mirror.new()
	match_scene.area=[6,2,5][chapter]
	if DisplayServer.get_name()=="headless": match_scene.effects_gain=0
	root.add_child(match_scene)
	match_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match_scene.set_physics_process(false)
	match_scene.reset_round(false)
	match_scene.age=65
	var gap: float=96 if chapter==2 else (225 if chapter==0 else 270)
	for i in 2:
		var team:=match_scene.teams[i]
		team.assist.hearth_x=500+(i-.5)*gap
		team.assist.foe_x=1000-team.assist.hearth_x
		team.moves.body.meter=Ground.Personal.SUPER_COST if i==(1 if chapter==1 else 0) else 0
	previous=match_scene.teams[1 if chapter==1 else 0].view.stock.duplicate()
	note=Label.new()
	note.position=Vector2(52,130)
	note.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	note.add_theme_font_size_override("font_size",20)
	note.add_theme_constant_override("outline_size",5)
	note.modulate=Color("#ffedc7")
	match_scene.add_child(note)
	match chapter:
		0: set_note("Instruction","Daggers → Broadsword → Daggers")
		1: set_note("Instruction","Player 2 · Four Broadswords")
		2: set_note("Skewered!","Anti-air confirm")

func advance() -> void:
	if chapter>=3: return
	var owner:=1 if chapter==1 else 0
	var p:=match_scene.teams[owner]
	var other:=match_scene.teams[1-owner]
	if chapter<=1:
		if tick==8: motion(owner,false)
		if tick>=21 and tick<=69 and (tick-21)%16==0:
			var slot := (tick-21)/16
			if chapter==1: tap(KEY_U)
			elif slot<ORDER.size(): tap(ORDER[slot])
		if chapter==1 and tick==95: key(KEY_DOWN)
		if chapter==0:
			if tick==94: key(KEY_RIGHT)
			if tick==120: key(KEY_RIGHT,false)
			if p.assist.instruction.state=="vault" and not jumped:
				tap(KEY_UP)
				jumped=p.moves.body.air_tick>=0
				set_note("Vault finisher","Hearth jumps while Alloy drives the blade")
		else:
			if p.assist.instruction.state=="relay" and p.assist.instruction.index==1 and other.stun==0:
				if step_from<0:
					key(KEY_DOWN,false)
					key(KEY_RIGHT)
					step_from=other.assist.hearth_x
					set_note("18-frame gap","Player 1 steps in after the block")
				elif not stepped and other.assist.hearth_x-step_from>=9:
					key(KEY_RIGHT,false)
					key(KEY_DOWN)
					stepped=true
			if p.assist.instruction.state=="strike" and p.assist.instruction.index==3:
				set_note("Fourth Broadsword","One blade to bring home")
	else:
		if tick==10: tap(KEY_W)
		if tick==17: motion(0,true)
	match_scene._physics_process(1.0/60)
	if p.assist.instruction.state=="strike" and slots.size()<=p.assist.instruction.index:
		slots.append(p.assist.instruction.program[p.assist.instruction.index])
	if not p.view.strike.is_empty():
		if p.view.strike.get("finisher",false): dive=true
		if p.view.strike.get("last",false) and p.view.strike.result=="block": last_block=true
	if chapter<=1:
		for kind: String in Mirror.WEAPONS:
			if p.view.stock[kind]>previous.get(kind,0):
				returned.append(kind)
				set_note("Weapon returns"," → ".join(returned).capitalize())
		previous=p.view.stock.duplicate()
	if chapter==2 and other.moves.body.down_left>0: struck=true
	tick+=1
	if (chapter==0 and returned.size()==2) or (chapter==1 and returned.size()==1): hold+=1
	if hold==28 or tick>=1400 or (chapter==2 and tick==220): next()
