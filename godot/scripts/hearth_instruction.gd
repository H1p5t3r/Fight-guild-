extends RefCounted
## Alloy's independently advancing program. The five rack pieces are its only ammunition.
const Rack := preload("res://scripts/hearth_weapon_rack.gd")
const FREEZE := 84
const SPLIT := 16
const FIRST := 33
const GAP_FRAMES := 18
const HANDOFF_FLIGHT := 10
const DRIVE := 24
const FINISH := 39
const DAMAGE := {"daggers":6,"scythe":8,"hatchet":9,"broadsword":10}
static var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_instruction_art.json"))
var state := ""
var program: Array[String] = []
var index := 0
var since := 0
var bag_from := Vector2.ZERO
var bag_to := Vector2.ZERO
var bag_face := 1
var pieces_for_calls: Array[Rack.Piece] = []
var bag_empty_at := -1
var launch_clock := -1000
var side := 1
var vault_from := 0.0
var vault_to := 0.0

func can_start(phase: String) -> bool:
	return state.is_empty() and phase in ["perch","choose","approach","pickup","pull","return","offer","reseat"]

func begin(sim, view: Dictionary) -> void:
	sim.smoke(view.get("plane","seat"),sim.ax,"out",sim.face)
	sim.release_load(view)
	sim.confirmed = false
	sim.vulnerable = false
	sim.calls = 0
	sim.deliveries = 0
	sim.pushed = false
	sim.recovered_empty_handed = false
	sim.hop_to = -1
	sim.set_phase("instruction")
	program.clear()
	index = 0
	state = "input"
	view.merge({"plane":"hidden","vulnerable":false,"attack":"","intercept":"","cast":false,"strike":{}},true)

func enter(kind: String) -> bool:
	if state != "input" or program.size() >= 4 or not DAMAGE.has(kind): return false
	program.append(kind)
	return true

func launch(sim, view: Dictionary) -> void:
	bag_face = sim.hearth_face
	bag_from = Vector2(sim.hearth_x + 55*bag_face,-107)
	bag_to = Vector2(clampf(sim.foe_x-36*bag_face,70,930),-88)
	launch_clock = sim.clock
	since = sim.clock
	pieces_for_calls = sim.rack.pack_instruction(program)
	if pieces_for_calls.size() != program.size(): program.clear()
	side = -bag_face if not program.is_empty() and program[0] == "daggers" else bag_face
	bag_empty_at = -1 if has_packed_weapon() else launch_clock+SPLIT
	if program.is_empty():
		state = ""
		sim.outcome = ""
		sim.pose = "lift"
		sim.start_pickup()
	else:
		state = "bag"
	sync_stock(view,sim.rack)
	view.instruction_bag = bag(sim.clock)
	view.instruction_throw = 2

func sync_stock(view: Dictionary, rack: Rack) -> void:
	var stock: Dictionary = view.get("stock",{})
	for kind in DAMAGE: stock[kind] = rack.stock(kind)
	view.stock = stock
	view.daggers = stock.daggers
	view.broadsword = stock.broadsword

func has_packed_weapon() -> bool:
	return pieces_for_calls.any(func(p: Rack.Piece) -> bool: return p.state == Rack.State.PACKED)

func bag_position(clock: int) -> Vector2:
	var age := clock-launch_clock
	var flight := clampf(float(age)/SPLIT,0,1)
	var at := bag_from.lerp(bag_to,flight) + Vector2.UP*48*sin(PI*flight)
	var fall := clampf(float(age-SPLIT)/17.0,0,1)
	at.x += bag_face*20.0*fall
	at.y = lerpf(at.y,-16,fall*fall)
	return at

func bag(clock: int) -> Dictionary:
	var age := clock-launch_clock
	if launch_clock < 0 or age < 0: return {}
	var fade := clock-bag_empty_at if bag_empty_at >= 0 else 0
	if fade > 12: return {}
	var at := bag_position(clock)
	var tilt := .42*smoothstep(0,SPLIT,age)*(1-smoothstep(SPLIT,FIRST,age))
	return {"at":at,"face":bag_face,"grounded":age>=FIRST,"angle":bag_face*tilt,"cel":2 if age>=SPLIT else (1 if age>7 else 0),"alpha":1.0-smoothstep(4,12,fade)}

func cancel(sim, view: Dictionary) -> void:
	if has_packed_weapon():
		sim.smoke("pitch",bag_position(sim.clock).x,"out",bag_face)
		sim.rack.unpack_unused()
		sync_stock(view,sim.rack)
	view.instruction_bag = {}
	view.instruction_throw = -1
	state = ""
	program.clear()
	pieces_for_calls.clear()
	index = 0
	launch_clock = -1000
	bag_empty_at = -1

func round_ended(sim, view: Dictionary) -> void:
	if state.is_empty() or (state=="vault" and sim.clock-since>=DRIVE): return
	cancel(sim,view)
	sim.release_load(view)
	sim.vulnerable = false
	sim.confirmed = false
	sim.set_phase("withdraw")
	view.merge({"vault":{},"attack":"","intercept":"","vulnerable":false,"instruction_bag":{},"instruction_throw":-1},true)

func status(rack: Rack) -> String:
	if state in ["bag","relay","strike","vault"] and not program.is_empty():
		var kind := program[index].capitalize()
		if state == "vault": return "Vault  ·  " + kind
		var label := "Next" if state == "relay" else "Instruction"
		return "%s  %d/%d  ·  %s" % [label,index+1,program.size(),kind]
	if not rack.delivery_order.is_empty():
		for kind in rack.delivery_order:
			if rack.stock(kind) < (2 if kind=="daggers" else 1):
				return "Returning  ·  " + kind.capitalize()
	return ""

func mark_event(event: Dictionary) -> void:
	event.instruction = true
	event.slot = index
	event.last = index == program.size()-1

static func strike_data(event: Dictionary, ordinary: Dictionary) -> Dictionary:
	if not event.get("instruction",false): return ordinary
	var d := ordinary.duplicate()
	d.damage = 17 if event.get("finisher",false) else DAMAGE[event.weapon]
	if event.get("finisher",false):
		d.down = 58
		d.stun = 17
	elif event.get("last",false) and event.result == "hit":
		d.stun = 76
	return d

func go_home(sim) -> void:
	state = ""
	program.clear()
	pieces_for_calls.clear()
	index = 0
	sim.active = null
	sim.confirmed = false
	sim.pose = "lift"
	sim.set_phase("withdraw")

func next_slot(sim) -> void:
	if index == program.size()-1:
		go_home(sim)
		return
	index += 1
	sim.smoke("pitch",sim.ax,"out",sim.face)
	sim.active = null
	sim.confirmed = false
	state = "relay"
	since = sim.clock
	sim.set_phase("instruction")

func start_vault(sim) -> void:
	state = "vault"
	since = sim.clock
	vault_from = sim.ax
	vault_to = clampf(sim.foe_x + side*22,10,990)
	sim.confirmed = false
	sim.pushed = false
	sim.set_phase("instruction")

func vault_frame(sim, age: int) -> Dictionary:
	var travel := smoothstep(1,DRIVE,age)
	var x := lerpf(vault_from,vault_to,travel)
	var y := -132*sin(PI*travel)
	var key := 0
	if age>=3: key=1
	if age>=8: key=2
	if age>=13: key=3
	if age>=21: key=4
	if age>=29: key=5
	var kind: String = program.back()
	var socket: Vector2 = Vector2(art.vault.frames[key].grip[0],art.vault.frames[key].grip[1])
	var axis: Vector2 = sim.grip_to_tip(kind,0,1)
	var direction := [-.64,-1.32,-2.3,-1.82,1.91,1.91]
	var angle := float(direction[key])
	if key == 3: angle = lerpf(-1.82,-.94,smoothstep(14,20,age))
	if key == 4: angle = lerpf(.22,1.91,smoothstep(21,DRIVE,age))
	y -= maxf(0,socket.y+axis.length()*sin(1.91)+1)*smoothstep(19,DRIVE,age)*(1-smoothstep(DRIVE+4,FINISH,age))
	var at := Vector2(x,y)
	var grip := at+Vector2(socket.x*side,socket.y)
	var tip := grip+Vector2(cos(angle)*side,sin(angle))*axis.length()
	var weapon := {"id":kind,"point":tip,"angle":angle-axis.angle(),"facing":side,"planted":false}
	return {"at":at,"key":key,"age":age,"face":side,"steel":weapon,"grip":grip,"holding":age<=DRIVE+2}

func target_x(sim) -> float:
	return clampf(sim.foe_x-side*sim.TARGET_GAP,12,988)

## Each catch takes a real implement from the satchel or the floor. Position and guard are
## evaluated afresh at catch and contact, respectively; prior results never branch the list.
func step(sim) -> Dictionary:
	var view := {"plane":"hidden","entry":"","throw":{},"vault":{},"event":{}}
	var age: int = sim.clock-since
	if state == "input": return view
	if state in ["bag","relay"]:
		# next_slot records the previous recovery's final tick. Ages 1..GAP_FRAMES
		# contain no strike. The next catch begins on the following gameplay tick.
		var catch_at := FIRST if state=="bag" else GAP_FRAMES+1
		var piece := pieces_for_calls[index]
		var flight_start := catch_at-HANDOFF_FLIGHT
		if piece.state == Rack.State.PACKED and age >= flight_start and age < catch_at:
			var start := bag_position(since+flight_start) + Vector2.UP*12
			var t := float(age-flight_start)/HANDOFF_FLIGHT
			view.throw = sim.spinning_throw(program[index],side,bag_face,start,target_x(sim),t,38)
		if age == catch_at-4:
			if piece.state != Rack.State.PACKED: sim.smoke("pitch",piece.tip_position().x,"trail",side)
			sim.smoke("pitch",target_x(sim),"in",side)
		if age >= catch_at-3:
			sim.ax = target_x(sim)
			sim.face = side
			view.plane = "pitch"
			if age < catch_at: view.entry = program[index]
		if age == catch_at:
			if not sim.rack.begin_instruction_strike(piece,index==0):
				cancel(sim,view)
				go_home(sim)
				return view
			if bag_empty_at < 0 and not has_packed_weapon(): bag_empty_at = sim.clock
			sim.active = piece
			sim.strike_start = sim.clock
			sim.resolved = false
			sim.confirmed = false
			sim.outcome = "live"
			sim.pushed = false
			sim.set_phase("action")
			state = "strike"
	elif state == "vault":
		view.plane = "pitch"
		if age <= DRIVE: vault_to = clampf(sim.foe_x+side*22,10,990)
		view.vault = vault_frame(sim,age)
		if sim.active != null:
			sim.last_held = {"piece":sim.active,"tip":view.vault.steel.point,"face":side,"scale":1.0,"angle":view.vault.steel.angle}
		sim.ax = view.vault.at.x
		if age == DRIVE:
			view.event = {"instruction":true,"finisher":true,"result":"hit","weapon":program.back(),"point":Vector2(sim.foe_x,-26),"slot":index}
			sim.smoke("pitch",sim.foe_x,"trail",-side)
		if age == DRIVE+3 and sim.active != null:
			var tip: Vector2 = view.vault.steel.point
			var mark := Vector2(clampf(tip.x,12,988),0)
			sim.rack.discard(sim.active,sim.field_id,tip,mark,side,7,view.vault.steel.angle)
			sim.active = null
		if age >= FINISH: go_home(sim)
	return view
