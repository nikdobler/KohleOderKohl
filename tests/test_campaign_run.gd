extends RefCounted
## Kampagne im Zusammenhang: Ziele der Reihe nach, Zuzug, Zeitalter-Sperre,
## Merker fuer Entscheidungen und die Uebernahme der Siedlung ins naechste Kapitel.
## Den ganzen Durchlauf mit Zeitmessung macht tools/play_campaign.gd.

const _SAVE := "user://test_campaign_run.json"

var _failures: Array = []

func run() -> Array:
	_test_goal_sequence()
	_test_settlers()
	_test_epoch_lock_and_bonuses()
	_test_flags_are_connected()
	_test_settlement_carries_over()
	return _failures

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures.append(message)

func _test_goal_sequence() -> void:
	var s := Scenario.from_def({"goals": [
		{"description": "a", "trigger": {"type": "produced_at_least", "resource": "wood", "amount": 10}},
		{"description": "b", "trigger": {"type": "produced_at_least", "resource": "wood", "amount": 10}},
	]})
	s.start_tick = 100
	s.stage_start_tick = 100
	s.start_produced = {"wood": 5}
	s.stage_start_produced = {"wood": 5}
	_check(s.finish_goal(s.local_state({"tick": 110, "produced": {"wood": 14}})).is_empty(), "Ziel zaehlt Ware von vor dem Kapitel")
	_check(s.finish_goal(s.local_state({"tick": 120, "produced": {"wood": 15}})).get("description", "") == "a", "Ziel a nicht erreicht")
	var state := s.local_state({"tick": 130, "produced": {"wood": 20}})
	_check(state["stage_ticks"] == 10 and state["tick"] == 30, "Zaehler ab Ziel- bzw. Kapitelbeginn falsch: %s" % state)
	_check(s.finish_goal(state).is_empty() and not s.completed, "Ziel b darf nicht mit der Ware von a erfuellt sein")
	var copy := Scenario.from_def(s._def)
	copy.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check(not copy.finish_goal(copy.local_state({"tick": 140, "produced": {"wood": 25}})).is_empty() and copy.completed, "Ziel b nach dem Laden nicht erreichbar")

func _test_settlers() -> void:
	var e := Economy.new()
	e.settler_interval = 10
	e.satisfaction = 100
	e.population = 1
	e.stock[&"bread"] = 1000
	var house := BuildingInstance.new()
	house.housing_capacity = 3
	e.add_building(house)
	for i in 10:
		e.tick()
	_check(e.population == 2 and e.free_housing() == 2, "Nach 10 zufriedenen Zuegen kommt genau einer: %d" % e.population)
	for i in 100:
		e.tick()
	_check(e.population == 3, "Mehr Bewohner als Betten: %d" % e.population)
	e.satisfaction = 0
	e.stock.clear()
	for i in 10:
		e.tick()
	_check(e.population == 2, "Aus einem elenden Ort zieht niemand weg: %d" % e.population)

func _test_epoch_lock_and_bonuses() -> void:
	var r := Research.from_defs(Database.techs)
	var e := Economy.new()
	e.stock = {&"wood": 999, &"stone": 999}
	r.max_epoch = 1
	r.grant(&"stonemasonry")
	_check(not r.start_research(&"fortification", e)["ok"], "Festungsbau ist in der Bronzezeit erforschbar")
	r.max_epoch = 2
	_check(r.start_research(&"fortification", e)["ok"], "Festungsbau ist in der Eisenzeit gesperrt")
	r.grant(&"irrigation")
	r.grant(&"plough")
	_check(is_equal_approx(r.bonuses()["production"][&"wheat_farm"], 1.25 * 1.25), "Boni multiplizieren sich nicht")

## Jeder abgefragte Merker wird irgendwo gesetzt, jede Folge ist moeglich.
func _test_flags_are_connected() -> void:
	var set_flags: Dictionary = {}
	for npc in Database.dialogues.values():
		for dialogue in npc["dialogues"]:
			for node in dialogue["nodes"].values():
				for choice in node.get("choices", []):
					for effect in choice.get("effects", []):
						if effect["type"] == "flag":
							set_flags[effect["flag"]] = true
	var asked: Array = []
	for id in Database.scenarios:
		for event in Database.scenarios[id].get("events", []):
			_collect_flags(event["trigger"], asked)
		for goal in Scenario.from_def(Database.scenarios[id]).goals():
			_collect_flags(goal["trigger"], asked)
	for chapter in Database.campaign["chapters"]:
		for part in chapter.get("outro_parts", []):
			_collect_flags(part["trigger"], asked)
	_check(asked.size() > 20, "Kaum Entscheidungen mit Folgen: %d" % asked.size())
	for flag in asked:
		_check(set_flags.has(flag), "Merker '%s' wird nie gesetzt" % flag)

func _collect_flags(trigger: Dictionary, into: Array) -> void:
	if trigger["type"] == "flag":
		into.append(trigger["flag"])
	for part in trigger.get("of", []):
		_collect_flags(part, into)

func _test_settlement_carries_over() -> void:
	var controller: Node = load("res://scripts/game/game_controller.gd").new()
	controller.campaign_save_path = _SAVE
	(Engine.get_main_loop() as SceneTree).root.add_child(controller)
	controller._timer.stop()
	var bot: RefCounted = load("res://tools/campaign_bot.gd").new()
	bot.c = controller
	for id in ["kap_01", "kap_02"]:
		var result: Dictionary = bot.play_chapter(id)
		_check(result["ok"], "%s nicht geschafft: %s" % [id, result["goal"]])
	var cells: Array = controller._building_list()
	var people: int = controller._economy.population
	controller._campaign.from_dict(SaveManager.load_game(_SAVE))  # wie nach einem Neustart
	controller._on_campaign_chapter_selected("kap_03")
	_check(controller._building_list() == cells, "Kapitel 3 uebernimmt die Gebaeude nicht")
	_check(controller._economy.population == people, "Kapitel 3 uebernimmt die Bewohner nicht")
	_check(controller._flags.has("moorheim"), "Entscheidungen gehen zwischen den Kapiteln verloren")
	_check(controller._campaign_chapter == "kap_03" and controller._scenario.stage == 0, "Kapitel 3 startet nicht sauber")
	_check(Calendar.season(controller._economy.season_tick()) == &"spring", "Kapitel 3 beginnt in der falschen Jahreszeit")
	controller.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_SAVE))
