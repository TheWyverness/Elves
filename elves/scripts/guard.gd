extends RefCounted
## One fighter's shield: its timing and its block charges.

const RERAISE_DELAY := 0.35
const CHARGE_TIME := 4.0  # seconds to win back one charge

var parry_window := 0.22  # a hit this soon after raising is a parry
var max_charges := 4
var charges := 4
var recharge := 0.0  # progress towards the next charge, 0 to 1
var raised := false

var _age := 0.0
var _lockout := 0.0


func update(delta: float, wants_block: bool) -> void:
	_lockout = maxf(_lockout - delta, 0.0)
	if charges < max_charges:
		recharge += delta / CHARGE_TIME
		if recharge >= 1.0:
			recharge -= 1.0
			charges += 1
	if charges >= max_charges:
		recharge = 0.0
	if raised:
		_age += delta
		if not wants_block:
			lower()
	elif wants_block and _lockout == 0.0 and charges > 0:
		raised = true
		_age = 0.0


func lower() -> void:
	if raised:
		raised = false
		_lockout = RERAISE_DELAY


func can_parry() -> bool:
	return raised and _age <= parry_window


## Uses a charge on a blocked hit, and says whether that was the last one.
func spend_charge() -> bool:
	charges = maxi(charges - 1, 0)
	return charges == 0
