class_name Tutorial
extends RefCounted
## Tutorial — schrittweise Einfuehrung aus data/tutorial.json.
##
## Ein Schritt ist erledigt, wenn der Spieler die verlangte Handlung ausfuehrt
## ("action") oder der Spielzustand die Bedingung erfuellt ("trigger", Schema
## siehe [TriggerEval]). Reine Logik ohne Anzeige.

var _steps: Array = []
var _index: int = 0

static func from_def(def: Dictionary) -> Tutorial:
	var tutorial := Tutorial.new()
	tutorial._steps = def.get("steps", [])
	return tutorial

## Aktueller Schritt inkl. "number"/"count" oder {} nach dem letzten.
func current() -> Dictionary:
	if _index >= _steps.size():
		return {}
	var step: Dictionary = _steps[_index].duplicate()
	step["number"] = _index + 1
	step["count"] = _steps.size()
	return step

## Handlung des Spielers; true, wenn damit ein Schritt erledigt ist.
func notify_action(action: StringName) -> bool:
	if _index >= _steps.size() or String(_steps[_index].get("action", "")) != String(action):
		return false
	_index += 1
	return true

## Spielzustand pruefen; ueberspringt auch Schritte, die schon erfuellt sind.
func update(state: Dictionary) -> bool:
	var before := _index
	while _index < _steps.size() and _steps[_index].has("trigger") \
			and TriggerEval.met(_steps[_index]["trigger"], state):
		_index += 1
	return _index != before

func skip() -> void:
	_index = _steps.size()
