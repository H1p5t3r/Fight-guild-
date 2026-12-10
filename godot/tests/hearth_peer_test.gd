extends SceneTree
const Peer := preload("res://scripts/hearth_peer.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")

var failures := 0
var peers: Array[Peer] = []
var bouts: Array[Mirror] = []
var games: Array[Control] = []

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	# Let the OS reserve a free port for this test.
	var port_probe := UDPServer.new()
	if port_probe.listen(0,"127.0.0.1") != OK:
		printerr("Could not reserve a loopback port")
		quit(1)
		return
	var port := port_probe.get_local_port()
	port_probe.stop()
	for i in 2:
		var game = load("res://main.tscn").instantiate()
		root.add_child(game)
		games.append(game)
		game.menu_action("matches")
		game.menus.versus_poster.choices[2].pressed.emit()
		var popup: Window
		for child in game.get_children():
			if child is Window and child.title == "Project G · Hearth & Alloy": popup=child
		# Two local clients share one test viewport. Each game normally owns its own.
		popup.exclusive = false
		var setup = popup.get_child(0)
		setup.venue.select(4 if i==0 else 6)
		var mode: int = setup.opponent.get_item_index(10+i)
		setup.opponent.select(mode)
		setup.opponent.item_selected.emit(mode)
		var ports: Array = setup.find_children("*","SpinBox",true,false)
		ports.front().value = port
		setup.play.pressed.emit()
		var b := popup.get_child(0) as Mirror
		b.effects_gain = 0
		bouts.append(b)
		var net = b.online as Peer
		peers.append(net)
		check(net.active,"Bind/connect DLC peer through Versus")
		net.match_ended.connect(func(): printerr("Peer ended: ",net.error))
		net.set_physics_process(false)
		net.set_process(false)
		net.match_started.connect(func(_reset):
			b.teams[1].health=120)
	var sent := {}
	var rolled := false
	var verified := false
	var rematch := false
	for t in 2200:
		for net in peers:
			# Deliver guest input in short batches to exercise live correction.
			if net.player == 1 or t%4==0: net._process(1.0/60 if net.player==1 else 4.0/60)
			if net.phase == "live":
				var n := net.simulation.frame()
				var mask := 0
				if net.player==0 and n%150==25: mask=net.bit("hatchet")
				if net.player==1 and n in [7,8]: mask=net.bit("daggers")
				net.keys = mask
				net._physics_process(1.0/60)
				rolled = rolled or net.session.rollbacks>0
				verified = verified or net.verified_through>=60
			if net.phase=="result" and not sent.has(net.player):
				sent[net.player]=true
				net.request_rematch()
		if not peers[0].active or not peers[1].active: break
		if peers[0].generation>=3 and peers[1].generation>=3 and peers[0].phase=="live" and peers[1].phase=="live":
			rematch=true
			break
		if t%10==0: await create_timer(.004).timeout
	check(peers[0].error.is_empty() and peers[1].error.is_empty(),"Peer errors %s / %s" % [peers[0].error,peers[1].error])
	check(bouts[1].area==4,"Host pitch selection reaches the guest")
	check(rolled and verified,"Both peers compare corrected state hashes while weapons are out")
	check(rematch and bouts[0].score.match_wins==[1,0] and bouts[1].score.match_wins==[1,0],"Two confirmed takeouts lead to mutual rematch: %s / %s" % [peers[0].phase,peers[1].phase])
	for net in peers: net.close()
	for game in games: game.free()
	await create_timer(.2).timeout
	print("Hearth peer rollback: %d failures" % failures)
	quit(int(failures!=0))
