class_name Wallet
extends RefCounted
## GDM-11: two wallets (Drift Dollars "dd", Gold "gold"), never negative, every change logged.

const MAX_LEDGER := 100

var dd := 0
var gold := 0
var ledger: Array[Dictionary] = []   # {cur, amount (+/-), source, balance}


func balance(cur: String) -> int:
	return dd if cur == "dd" else gold


func shortfall(cur: String, price: int) -> int:
	return maxi(0, price - balance(cur))


func add(cur: String, amount: int, source: String) -> bool:
	if amount < 0 or (cur != "dd" and cur != "gold"):
		return false
	_apply(cur, amount, source)
	return true


## Returns false (and changes nothing) if the balance is too low.
func spend(cur: String, amount: int, source: String) -> bool:
	if amount < 0 or (cur != "dd" and cur != "gold") or balance(cur) < amount:
		return false
	_apply(cur, -amount, source)
	return true


## Both currencies in one step: wallet and ledger change together.
func grant(dd_amount: int, gold_amount: int, source: String) -> void:
	if dd_amount > 0:
		_apply("dd", dd_amount, source)
	if gold_amount > 0:
		_apply("gold", gold_amount, source)


func _apply(cur: String, amount: int, source: String) -> void:
	if cur == "dd":
		dd += amount
	else:
		gold += amount
	ledger.append({"cur": cur, "amount": amount, "source": source, "balance": balance(cur)})
	if ledger.size() > MAX_LEDGER:
		ledger.pop_front()


func to_dict() -> Dictionary:
	return {"dd": dd, "gold": gold, "ledger": ledger.duplicate(true)}


## Returns null for invalid data.
static func from_dict(d: Variant) -> Wallet:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var w := Wallet.new()
	var dv: Variant = d.get("dd")
	var gv: Variant = d.get("gold")
	if (typeof(dv) != TYPE_INT and typeof(dv) != TYPE_FLOAT) or (typeof(gv) != TYPE_INT and typeof(gv) != TYPE_FLOAT):
		return null
	w.dd = int(dv)
	w.gold = int(gv)
	if w.dd < 0 or w.gold < 0:
		return null
	for e in d.get("ledger", []):
		if typeof(e) == TYPE_DICTIONARY:
			w.ledger.append({"cur": str(e.get("cur", "")), "amount": int(e.get("amount", 0)), "source": str(e.get("source", "")), "balance": int(e.get("balance", 0))})
	return w
