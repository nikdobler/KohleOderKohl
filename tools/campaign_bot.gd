extends RefCounted
## Spielt Kampagnenkapitel ueber den echten GameController durch und misst die
## Spielzeit in Zuegen (1 Zug = 1 Sekunde bei Tempo 1x). Handelt hoechstens alle
## ACT_EVERY Zuege einmal, damit das Tempo dem eines Menschen aehnelt.

const ACT_EVERY := 6
const MAX_TICKS := 9000

var c: Node  # GameController
var choice := 0  # bevorzugte Antwort in Dialogen
var log_goals: Array = []  # [Ziel, Zug]
var min_keep := 1.0
var _want: Dictionary = {}  # Gebaeude -> gewuenschte Arbeiter
var _asked: Dictionary = {}  # Schutz gegen Kreise in der Bedarfskette
var _saving := false  # auf etwas sparen, statt weiterzubauen

func play_chapter(chapter_id: String) -> Dictionary:
	c._on_campaign_chapter_selected(chapter_id)
	return play()

## Das laufende Szenario bis zum Ziel, zur Niederlage oder zur Zeitgrenze spielen.
func play() -> Dictionary:
	log_goals.clear()
	min_keep = 1.0
	var start: int = c._economy.tick_count
	var stage := 0
	while not c._scenario.completed:
		var t: int = c._economy.tick_count - start
		if t > MAX_TICKS or c._combat.status == CombatSystem.STATUS_DEFEAT:
			break
		c._on_tick()
		_answer()
		if t % ACT_EVERY == 0:
			_act()
		var keep: Dictionary = c._combat.keeps[CombatSystem.FACTION_PLAYER]
		min_keep = minf(min_keep, float(keep["hp"]) / keep["max_hp"])
		if c._scenario.stage != stage or c._scenario.completed:
			log_goals.append([stage + 1, t])
			stage = c._scenario.stage
	return {"ok": c._scenario.completed, "ticks": c._economy.tick_count - start, "goals": log_goals.duplicate(),
		"goal": c._scenario.goal_description(), "population": c._game_snapshot()["population"],
		"mood": c._economy.satisfaction, "soldiers": c._combat.player_unit_count(), "min_keep": min_keep,
		"quests": c._scenario.quest_states().filter(func(q: Dictionary) -> bool: return q["done"]).size(),
		"status": c._combat.status, "stock": c._economy.stock.duplicate()}

func _answer() -> void:
	var guard := 0
	while c._dialogue.is_active() and guard < 20:
		guard += 1
		var choices: Array = c._dialogue._current_node().get("choices", [])
		if choices.is_empty():
			c._on_dialogue_advance(-1)
			continue
		for offset in choices.size():
			var index := (choice + offset) % choices.size()
			if c._choice_allowed(choices[index]):
				c._on_dialogue_advance(index)
				break

func _act() -> void:
	_want.clear()
	_asked.clear()
	_saving = false
	var pop: int = c._economy.residents()
	var power: float = c._economy.productivity()
	var bakers := ceili((pop + 4) * 1.35 / (float(c._economy.food_interval) / c._economy.work_interval * power * _bonus(&"bakery")))
	_want[&"bakery"] = bakers
	_want[&"wheat_farm"] = ceili(bakers * 1.4 / _bonus(&"wheat_farm"))
	_want[&"woodcutter"] = 2 + pop / 14
	if c._research.is_building_unlocked(&"quarry") and pop > 25:
		_want[&"quarry"] = 2
	if c._economy.satisfaction < 75 and c._economy.expectations > 0:
		_need_resource(&"beer", 3)
		_need_resource(&"cheese", 2)
	_serve(c._scenario.current_goal().get("trigger", {}))
	_defend(pop)
	_study()
	_staff()

func _bonus(id: StringName) -> float:
	return float(c._economy.production_bonus.get(id, 1.0))

## Bedarf aus der aktuellen Zielbedingung ableiten.
func _serve(trigger: Dictionary) -> void:
	match String(trigger.get("type", "")):
		"all":
			for part: Dictionary in trigger["of"]:
				_serve(part)
		"stock_at_least", "produced_at_least":
			_need_resource(StringName(trigger["resource"]), 4 + 2 * c._scenario.epoch())
		"building_at_least":
			var id := StringName(trigger["building"])
			if _count(id) < int(trigger["amount"]):
				_build(id)
		"tech_researched":
			_research(StringName(trigger["tech"]))
		"population_at_least":
			_want[&"woodcutter"] += 2
			_grow()
		"soldiers_at_least":
			if c._combat.player_unit_count() < int(trigger["amount"]):
				_recruit()
		"satisfaction_at_least":
			for luxury: StringName in [&"beer", &"cheese", &"fish"]:
				_need_resource(luxury, 4)
		"combat_status":
			if c._combat.player_unit_count() < 12 + 6 * c._scenario.epoch() and c._combat.player_stance == CombatSystem.STANCE_GUARD:
				_recruit()
			elif c._combat.player_stance == CombatSystem.STANCE_GUARD:
				c._on_stance_toggle()

func _defend(pop: int) -> void:
	if c._scenario.epoch() >= 2 and c._combat.player_unit_count() < pop / 5:
		_recruit()
	if c._research.is_building_unlocked(&"tower") and _count(&"tower") < c._scenario.epoch():
		_build(&"tower")

## Nebenbei forschen, was bezahlbar und frei ist.
func _study() -> void:
	if c._research.active != &"" or _saving:
		return
	for id in c._research.tech_ids():
		if c._research.status(id) == Research.STATUS_AVAILABLE and c._research.get_cost(id).keys().all(
				func(r: StringName) -> bool: return c._economy.get_stock(r) >= 2 * int(c._research.get_cost(id)[r])):
			c._on_research_requested(id)
			return

func _count(id: StringName) -> int:
	return c._economy.buildings.filter(func(b: BuildingInstance) -> bool: return b.def_id == id).size()

func _need_resource(id: StringName, workers: int) -> void:
	if _asked.has(id):
		return
	_asked[id] = true
	for building in Database.buildings:
		var def: Dictionary = Database.buildings[building]
		if def.get("produces", "") != String(id):
			continue
		var typed := StringName(building)
		_want[typed] = int(_want.get(typed, 0)) + workers
		for input in def.get("consumes", {}):
			_need_input(StringName(input), workers * int(def["consumes"][input]))
		return

func _need_input(id: StringName, per_round: int) -> void:
	for building in Database.buildings:
		var def: Dictionary = Database.buildings[building]
		if def.get("produces", "") == String(id):
			var typed := StringName(building)
			var count := ceili(per_round / float(def["production_per_tick"]) / _bonus(typed))
			_want[typed] = int(_want.get(typed, 0)) + count
			for input in def.get("consumes", {}):
				_need_input(StringName(input), count * int(def["consumes"][input]))

func _research(id: StringName) -> void:
	if c._research.active != &"" or c._research.is_researched(id):
		return
	for prereq in c._research._defs[id]["prerequisites"]:
		if not c._research.is_researched(prereq):
			_research(prereq)
			return
	if not _affordable(c._research.get_cost(id)):
		return
	c._on_research_requested(id)

## Fehlt etwas fuer die Kosten, wird es beschafft und darauf gespart.
func _affordable(cost: Dictionary) -> bool:
	var ok := true
	for res in cost:
		if c._economy.get_stock(StringName(res)) < int(cost[res]):
			ok = false
			_saving = true
			_need_resource(StringName(res), 4)
	return ok

func _build(id: StringName) -> bool:
	if not c._research.is_building_unlocked(id):
		_research(c._research._locking_tech_building[id])
		return false
	if not _affordable(Database.buildings[id].get("cost", {})):
		return false
	var cell := _free_cell(id)
	if cell == Vector2i.MAX:
		return false
	c._on_build(id, cell)
	return true

func _free_cell(id: StringName) -> Vector2i:
	var keep: Vector2i = c._economy.buildings[0].cell
	for r in range(1, 26):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and c._can_build(id, keep + Vector2i(x, y))["ok"]:
					return keep + Vector2i(x, y)
	return Vector2i.MAX

func _recruit() -> void:
	for unit: StringName in [&"knight", &"crossbowman", &"swordsman"]:
		if not c._recruit_options().has(unit):
			continue
		if c._economy.free_housing() <= 0:
			_grow()
			return
		var cost: Dictionary = Database.units[unit]["cost"]
		if cost.keys().all(func(r: String) -> bool: return c._economy.get_stock(StringName(r)) >= int(cost[r])):
			c._on_recruit(unit)
			return
	if c._recruit_options().has(&"knight"):
		_need_resource(&"weapons", 2)

func _grow() -> void:
	if c._economy.residents() + 4 > c._economy.housing_capacity():
		_build(&"house")

## Leute verteilen; fehlen Arbeitsplaetze, wird gebaut, fehlen Betten, ein Haus.
func _staff() -> void:
	var winter: bool = Calendar.season(c._economy.season_tick()) == &"winter"
	for id: StringName in _all_workplaces():
		var surplus: int = c._economy.workers_of(id) - int(_want.get(id, 0))
		if surplus > 0 and (c._economy.free_housing() <= 0 or id == &"jeweler" or (_saving and id == &"smithy")):
			c._on_worker_change(id, -1)
	for id: StringName in _want:
		if winter and id in [&"wheat_farm", &"vineyard"]:
			continue
		var missing: int = int(_want[id]) - c._economy.workers_of(id)
		if missing <= 0:
			continue
		if c._economy.free_housing() <= 0:
			_grow()
			return
		if c._economy.workers_of(id) < c._economy.max_workers_of(id):
			for i in missing:
				c._on_worker_change(id, 1)
		elif _build(id):
			return

func _all_workplaces() -> Array:
	return Database.buildings.keys().map(func(id: String) -> StringName: return StringName(id))
