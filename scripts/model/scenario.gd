class_name Scenario
extends RefCounted
## Scenario — datengetriebenes Szenario (M7, goal §5).
##
## Eine Datei in /data/scenarios/*.json beschreibt Startbedingungen (Bestand,
## Gebaeude, Forschung), ein Ziel und Events ("Ernteausfall" & Co.) — alles
## als Regeln, kein Sondercode. Bedingungen laufen ueber [TriggerEval] (wie
## Dialoge), Effekte sind typisierte Regeln auf der [Economy]. Rein und
## headless testbar.

const EPOCHS: Array[String] = ["Bronzezeit", "Eisenzeit", "Mittelalter", "Renaissance"]

var _def: Dictionary = {}
var _fired: Dictionary = {}        # event_id -> true (Events feuern einmalig)
var _quests_done: Dictionary = {}  # quest_id -> true (Auftraege schliessen einmalig ab)
var completed: bool = false
## Hauptziele werden der Reihe nach erfuellt ("goals"); kurze Szenarien haben
## nur eines ("goal").
var stage: int = 0
var start_tick: int = 0        # Kapitelbeginn: Zug-Bedingungen zaehlen ab hier
var stage_start_tick: int = 0
## Hergestellte Waren zu Kapitel- und Zielbeginn (Ware -> Menge).
var start_produced: Dictionary = {}
var stage_start_produced: Dictionary = {}

static func from_def(def: Dictionary) -> Scenario:
	var scenario := Scenario.new()
	scenario._def = def
	return scenario

func display_name() -> String:
	return _def.get("display_name", "Freies Spiel")

func goal_description() -> String:
	return current_goal().get("description", "")

func goals() -> Array:
	return _def.get("goals", [_def.get("goal", {})])

func current_goal() -> Dictionary:
	return goals()[mini(stage, goals().size() - 1)]

## Schnappschuss mit Zaehlern ab Kapitel- und Zielbeginn.
func local_state(state: Dictionary) -> Dictionary:
	var local := state.duplicate()
	local["tick"] = int(state.get("tick", 0)) - start_tick
	local["stage"] = stage
	local["produced"] = _since(state, stage_start_produced)
	local["produced_chapter"] = _since(state, start_produced)
	local["stage_ticks"] = int(state.get("tick", 0)) - stage_start_tick
	return local

## Zaehlbarer Fortschritt des Ziels ({"current", "target"} oder {}).
func goal_progress(state: Dictionary) -> Dictionary:
	return TriggerEval.progress(current_goal().get("trigger", {}), state)

static func _since(state: Dictionary, base: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for id in state.get("produced", {}):
		made[id] = int(state["produced"][id]) - int(base.get(id, 0))
	return made

## Start-Bestand (StringName -> int).
func start_stock() -> Dictionary:
	var stock: Dictionary = {}
	for key in _def.get("start", {}).get("stock", {}):
		stock[StringName(key)] = int(_def["start"]["stock"][key])
	return stock

## Start-Gebaeude in Bau-Reihenfolge: [{"id": StringName, "workers": int}].
func start_buildings() -> Array:
	var buildings: Array = []
	for entry in _def.get("start", {}).get("buildings", []):
		buildings.append({"id": StringName(entry.get("id", "")), "workers": int(entry.get("workers", 0))})
	return buildings

func start_population() -> int:
	return int(_def.get("start", {}).get("population", 0))

## Szenario-spezifische Gegner-Anpassung (M12): wird ueber die Standard-
## Konfiguration aus enemy.json gelegt (z. B. haertere Wellen bei Belagerung).
func enemy_override() -> Dictionary:
	return _def.get("enemy", {})

## Kampagnen-Kapitel erscheinen nicht in der freien Szenario-Auswahl (M14).
func campaign_only() -> bool:
	return _def.get("campaign_only", false)

## Tempo-Vorgaben des Szenarios (Arbeitsgang, Mahlzeit, Abstand der Auftritte).
func pace(key: String, fallback: int) -> int:
	return int(_def.get("pace", {}).get(key, fallback))

## Figuren, die von sich aus auftreten (leer = alle).
func cast() -> Array:
	return _def.get("cast", [])

## Zeitalter 1..4; ohne Angabe sind alle Techniken offen.
func epoch() -> int:
	return int(_def.get("epoch", 4))

func epoch_name() -> String:
	return EPOCHS[epoch() - 1] if _def.has("epoch") else ""

## Beginnt mit diesem Kapitel ein neues Zeitalter?
func new_age() -> bool:
	return _def.get("new_age", false)

## Welt-Seed; ohne Angabe jedes Mal eine neue Landschaft.
func start_seed() -> int:
	return int(_def.get("start", {}).get("seed", randi()))

## Zu Beginn bereits erforschte Technologien.
## Saison, in der das Szenario beginnt (Standard Fruehling, M-Startsaison).
## Versetzt den Jahreszeiten-Lauf, sodass z. B. eine Winter-Partie sofort mit
## ruhenden Feldern startet.
func start_season() -> StringName:
	return StringName(_def.get("start", {}).get("season", "spring"))

## Siedlungstyp des Szenarios (Standard "heartland", M-Gebaeudevarianten) —
## bestimmt die optischen Gebaeude-Stile.
func start_settlement_type() -> StringName:
	return StringName(_def.get("start", {}).get("settlement_type", "heartland"))

func start_researched() -> Array:
	var researched: Array = []
	for id in _def.get("start", {}).get("researched", []):
		researched.append(StringName(id))
	return researched

## Prueft alle Event-Trigger gegen den Schnappschuss und liefert die jetzt
## feuernden Events (jedes Event feuert genau einmal).
func pending_events(state: Dictionary) -> Array:
	var fired_now: Array = []
	for event in _def.get("events", []):
		var id := String(event.get("id", ""))
		if _fired.has(id):
			continue
		if not TriggerEval.met(event.get("trigger", {}), state):
			continue
		_fired[id] = true
		fired_now.append(event)
	return fired_now

## Prueft offene Auftraege (Side-Quests, M14) gegen den Schnappschuss und
## liefert die jetzt abgeschlossenen (jeder Auftrag schliesst genau einmal ab).
func pending_quests(state: Dictionary) -> Array:
	var done_now: Array = []
	for quest in _def.get("quests", []):
		var id := String(quest.get("id", ""))
		if _quests_done.has(id):
			continue
		if not TriggerEval.met(quest.get("trigger", {}), state):
			continue
		_quests_done[id] = true
		done_now.append(quest)
	return done_now

## Auftragsliste fuer das Quest-Log der UI: Beschreibung + erledigt?
func quest_states() -> Array:
	var states: Array = []
	for quest in _def.get("quests", []):
		states.append({
			"description": quest.get("description", ""),
			"done": _quests_done.has(String(quest.get("id", ""))),
		})
	return states

## Zielpruefung mit Flanke: true genau in dem Moment, in dem das Ziel
## erstmals erreicht wird; danach bleibt [member completed] gesetzt.
func check_goal(state: Dictionary) -> bool:
	return not finish_goal(state).is_empty() and completed

## Schliesst das aktuelle Hauptziel ab, sobald es erfuellt ist, und rueckt zum
## naechsten vor. Rueckgabe: das erreichte Ziel oder {}.
func finish_goal(state: Dictionary) -> Dictionary:
	if completed or not TriggerEval.met(current_goal().get("trigger", {}), state):
		return {}
	var done := current_goal()
	if stage + 1 >= goals().size():
		completed = true
	else:
		stage += 1
		stage_start_tick = start_tick + int(state.get("tick", 0))
		for id in state.get("produced", {}):
			stage_start_produced[id] = int(stage_start_produced.get(id, 0)) + int(state["produced"][id])
	return done

## Wendet Event-Effekte auf die Wirtschaft an (Regel-Typen: stock_add,
## stock_multiply, satisfaction_add). Rueckgabe: veraenderte Ressourcen-IDs.
static func apply_effects(effects: Array, economy: Economy) -> Array:
	var changed: Array = []
	for effect in effects:
		var resource := StringName(effect.get("resource", ""))
		match String(effect.get("type", "")):
			"stock_add":
				economy.stock[resource] = maxi(0, economy.get_stock(resource) + int(effect.get("amount", 0)))
				changed.append(resource)
			"stock_multiply":
				economy.stock[resource] = maxi(0, roundi(economy.get_stock(resource) * float(effect.get("factor", 1.0))))
				changed.append(resource)
			"satisfaction_add":
				economy.satisfaction = clampi(economy.satisfaction + int(effect.get("amount", 0)), 0, 100)
			"wave", "dialogue", "flag", "units", "desert":
				pass  # behandelt der Controller
			_:
				push_warning("Scenario: unbekannter Effekt-Typ '%s'" % effect.get("type", ""))
	return changed

## Serialisiert Feuer-Status, Auftraege und Zielerreichung fuer den Spielstand.
func to_dict() -> Dictionary:
	return {"fired": _fired.keys(), "quests": _quests_done.keys(), "completed": completed,
		"stage": stage, "start_tick": start_tick, "stage_start_tick": stage_start_tick,
		"start_produced": start_produced.duplicate(), "stage_start_produced": stage_start_produced.duplicate()}

func from_dict(d: Dictionary) -> void:
	_fired.clear()
	for id in d.get("fired", []):
		_fired[String(id)] = true
	_quests_done.clear()
	for id in d.get("quests", []):
		_quests_done[String(id)] = true
	completed = bool(d.get("completed", false))
	stage = int(d.get("stage", 0))
	start_tick = int(d.get("start_tick", 0))
	stage_start_tick = int(d.get("stage_start_tick", 0))
	start_produced = d.get("start_produced", {}).duplicate()
	stage_start_produced = d.get("stage_start_produced", {}).duplicate()
