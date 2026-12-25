extends RefCounted
## Timing of one fighter's shield.

const PARRY_WINDOW := 0.22  # a hit this soon after raising is a parry
const RERAISE_DELAY := 0.35

var raised := false

var _age := 0.0
var _lockout := 0.0


func update(delta: float, wants_block: bool) -> void:
	_lockout = maxf(_lockout - delta, 0.0)
	if raised:
		_age += delta
		if not wants_block:
			lower()
	elif wants_block and _lockout == 0.0:
		raised = true
		_age = 0.0


func lower() -> void:
	if raised:
		raised = false
		_lockout = RERAISE_DELAY


func can_parry() -> bool:
	return raised and _age <= PARRY_WINDOW
