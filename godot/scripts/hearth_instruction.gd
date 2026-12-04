extends RefCounted
## Alloy's independently advancing program. The five rack pieces are its only ammunition.
const Rack := preload("res://scripts/hearth_weapon_rack.gd")
const FREEZE := 84
const SPLIT := 16
const FIRST := 33
const RELAY := 8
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
var thrown: Array[Rack.Piece] = []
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
	thrown = sim.rack.empty_pack(program)
	side = -bag_face if not program.is_empty() and program[0] == "daggers" else bag_face
	state = "bag"
	for kind in DAMAGE: view.stock[kind] = sim.rack.stock(kind)
	view.daggers = view.stock.daggers
	view.broadsword = view.stock.broadsword
	view.instruction_bag = bag(sim.clock)
	view.instruction_throw = 2

func bag(clock: int) -> Dictionary:
	var age := clock-launch_clock
	if age < 0 or age > SPLIT+12: return {}
	var t := clampf(float(age)/SPLIT,0,1)
	var at := bag_from.lerp(bag_to,t) + Vector2.UP*48*sin(PI*t)
	var after := maxi(0,age-SPLIT)
	at += Vector2(bag_face*after*1.2,after*(after*.37-2))
	return {"at":at,"face":bag_face,"angle":bag_face*(.42*t+.055*after),"cel":2 if age>=SPLIT else (1 if age>7 else 0),"alpha":1.0-smoothstep(5,12,after)}

func scatter(sim, at: Vector2) -> void:
	for p in thrown:
		if p.state != Rack.State.OUTBOUND: continue
		var slot: int = sim.rack.pieces.find(p)
		var spread := (slot-2)*38.0*bag_face
		var mark := Vector2(clampf(at.x+spread,24,976),0)
		var tip := at + Vector2(spread*.14,-absi(slot-2)*3)
		if sim.rack.discard(p,sim.field_id,tip,mark,bag_face,14+slot*2,-.9+slot*.42,true):
			p.turns = 1 if slot%2==0 else -1
	thrown.clear()

func cancel(sim) -> void:
	if not thrown.is_empty():
		var b := bag(sim.clock)
		scatter(sim,b.get("at",bag_to))
	state = ""
	program.clear()
	index = 0
	launch_clock = -1000

func round_ended(sim, view: Dictionary) -> void:
	if state.is_empty() or (state=="vault" and sim.clock-since>=DRIVE): return
	cancel(sim)
	sim.release_load(view)
	sim.vulnerable = false
	sim.confirmed = false
	sim.set_phase("withdraw")
	view.merge({"vault":{},"attack":"","intercept":"","vulnerable":false,"instruction_bag":{},"instruction_throw":-1},true)

func status(rack: Rack) -> String:
	if state in ["bag","relay","strike","vault"] and not program.is_empty():
		var kind := program[index].capitalize()
		return "Vault  ·  " + kind if state=="vault" else "Instruction  %d/%d  ·  %s" % [index+1,program.size(),kind]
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

## Each relay takes one real implement off the floor. The destination and guard are
## evaluated afresh at catch and contact, respectively; prior results never branch the list.
func step(sim) -> Dictionary:
	var view := {"plane":"hidden","entry":"","vault":{},"event":{}}
	var age: int = sim.clock-since
	if state == "input": return view
	if state == "bag" and age == SPLIT: scatter(sim,bag_to)
	if state in ["bag","relay"]:
		var catch_at := FIRST if state=="bag" else RELAY
		if not program.is_empty() and age == catch_at-4:
			var source = sim.rack.field_weapon(program[index])
			if source != null: sim.smoke("pitch",source.tip_position().x,"trail",side)
			sim.smoke("pitch",target_x(sim),"in",side)
		if not program.is_empty() and age >= catch_at-3:
			sim.ax = target_x(sim)
			sim.face = side
			view.plane = "pitch"
			view.entry = program[index]
		if age >= catch_at:
			if program.is_empty():
				sim.outcome = ""
				go_home(sim)
				return view
			var piece = sim.rack.field_weapon(program[index])
			if not sim.rack.take_field_weapon(piece): return view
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
