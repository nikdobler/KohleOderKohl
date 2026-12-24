extends RefCounted
## Einfuehrung: Schritte schalten nur auf die passende Handlung oder Bedingung weiter.

func run() -> Array:
	var failures: Array = []
	var t := Tutorial.from_def({"steps": [
		{"text": "a", "action": "camera"},
		{"text": "b", "trigger": {"type": "workers_at_least", "building": "bakery", "amount": 2}},
		{"text": "c", "trigger": {"type": "building_at_least", "building": "house", "amount": 3}},
		{"text": "d", "action": "done"},
	]})
	if t.notify_action(&"speed") or t.current()["number"] != 1:
		failures.append("falsche Handlung darf nicht weiterschalten")
	if not t.notify_action(&"camera") or t.current()["number"] != 2:
		failures.append("passende Handlung schaltet nicht weiter")
	if t.update({"workers": {"bakery": 1}, "buildings": {}}):
		failures.append("Bedingung noch nicht erfuellt, trotzdem weiter")
	t.update({"workers": {"bakery": 2}, "buildings": {"house": 3}})
	if t.current().get("number", 0) != 4:
		failures.append("bereits erfuellte Schritte werden nicht uebersprungen")
	t.skip()
	if not t.current().is_empty() or t.notify_action(&"done"):
		failures.append("nach dem Ueberspringen ist noch ein Schritt aktiv")
	for step: Dictionary in Database.tutorial["steps"]:
		if not step.has("action") and not step.has("trigger"):
			failures.append("Schritt ohne Abschluss: %s" % step["text"])
	return failures
