@abstract
extends RefCounted

@abstract func frame() -> int
@abstract func state_hash() -> int
@abstract func step(first: int, second: int, training := false) -> void
@abstract func rollback_save() -> Variant
@abstract func rollback_restore(saved: Variant) -> bool
@abstract func input_mask() -> int

func set_resimulating(_active: bool) -> void: pass
