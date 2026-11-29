extends SceneTree
func _initialize(): call_deferred("run")
func run():
	PoseTransitions.enabled = false
	var m:=CombatModel.new()
	var current=JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	m.load_file("res://data/workshop/"+current.file)
	var a=preload("res://scripts/arena.gd").new()
	root.add_child(a)
	a.size=Vector2(1000,600)
	var db:={}
	for c in 6:
		var actor:={}
		for slot in CombatModel.MOVE_IDS.size():
			var mv=m.move(c,slot)
			if not mv.enabled:continue
			m.reset([c,(c+1)%6])
			m.core.preview_place(0,15000,50000 if mv.air==1 else 0,10000)
			m.core.preview_place(1,95000,0,10000)
			m.step(0,0);m.core.preview_begin(0,slot)
			var keys:=[]
			for t in 420:
				var state=m.state();var f=state.players[0]
				if f.move!=slot:break
				a.refresh(m,state,false,false)
				var spr=a.sprites[0]
				var spec=[str(spr.get_meta("phase")),int(spr.get_meta("pose"))]
				if keys.is_empty() or keys[-1].slice(1)!=spec:
					keys.append([f.age]+spec)
				m.step(0,0)
			actor[str(slot)]=keys
		db[str(c)]=actor
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(db))
	quit()
