extends "res://scripts/rollback_simulation.gd"
const Checkpoint := preload("res://scripts/hearth_checkpoint.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const COMMANDS := ["left","right","guard","jump","punch","kick","Slash","Heavy","drive","dash","burst",
	"daggers","scythe","hatchet","broadsword"]

var bout: Mirror
var ticks := 0
var saved_gain := 0.0
var held := [0,0]

func _init(match_bout: Mirror) -> void:
	bout = match_bout

func frame() -> int: return ticks
func input_mask() -> int: return (1 << COMMANDS.size()) - 1

func rollback_save() -> Variant:
	return {"tick":ticks,"held":held.duplicate(),"bout":Checkpoint.save(bout)}

func rollback_restore(saved: Variant) -> bool:
	if not (saved is Dictionary and saved.has_all(["tick","held","bout"])): return false
	ticks = saved.tick
	held = saved.held.duplicate()
	Checkpoint.restore(bout,saved.bout)
	return true

func step(first: int,second: int,_training := false) -> void:
	var inputs := [first,second]
	for i in 2:
		var changed: int = held[i] ^ inputs[i]
		for index in COMMANDS.size():
			var bit := 1 << index
			if changed & bit and bout.phase == "fight":
				bout.apply_command(i,COMMANDS[index],(inputs[i] & bit)!=0)
	held = inputs
	bout._physics_process(1.0/60)
	ticks += 1

func set_resimulating(active: bool) -> void:
	if active:
		saved_gain = bout.effects_gain
		bout.effects_gain = 0
	else: bout.effects_gain = saved_gain

func state_hash() -> int:
	var saved: Dictionary = rollback_save()
	# Button glyphs reflect the local device and have no effect on instructions.
	saved.bout.match.erase("program_pad")
	return hash(saved)
