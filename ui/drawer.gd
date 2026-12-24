class_name Drawer
extends VBoxContainer
## Drawer — Bauleiste am unteren Rand: Reiter und die aufklappende Schublade mit
## Bauen, Arbeitern, Forschung, Truppen, Politik und Markt.

## Reiter: Knotenname -> [Beschriftung, Symbol, Handlung fuer die Einfuehrung].
const TABS: Dictionary = {
	"TabBuild": ["Bauen", &"ui_build", &"open_build"],
	"TabWorkers": ["Arbeiter", &"ui_workers", &"open_workers"],
	"TabResearch": ["Forschung", &"ui_research", &"open_research"],
	"TabMilitary": ["Truppen", &"resource_weapons", &"open_military"],
	"TabPolicy": ["Politik", &"ui_policy", &"open_policy"],
	"TabMarket": ["Markt", &"resource_gold", &"open_market"],
}
const _RATIONS: Array = ["Halbe", "Normale", "Doppelte"]
const _WORK: Array = ["Kurze", "Normale", "Lange"]
const _TAXES: Array = ["Keine", "Moderate", "Hohe"]
const _TRADE_LOT: int = 5
const _WIDTH: int = 1240

var stock: Dictionary = {}  # StringName -> int, vom HUD mitgefuehrt
var research_factor: int = 1  # Tempo des Szenarios, fuer die Daueranzeige
var _tabs: Dictionary = {}
var _panel: PanelContainer
var _scroll: ScrollContainer
var _pages: Dictionary = {}  # Reiter -> HFlowContainer
var _open := ""
var _worker_labels: Dictionary = {}
var _tech_status: Dictionary = {}
var _tech_buttons: Dictionary = {}
var _research_dirty := false
var _build_ids: Array = []
var _recruit_ids: Array = []
var _combat_over := false
var _keep_label: Label
var _army_label: Label
var _stance_button: Button
var _recruit_box: HFlowContainer
var _policy_labels: Dictionary = {}
var _productivity_label: Label

func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 4)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = _WIDTH
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.visible = false
	add_child(_panel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.minimum_size_changed.connect(func() -> void:
		_scroll.custom_minimum_size.y = minf(stack.get_combined_minimum_size().y, 372.0))
	_scroll.add_child(stack)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override(&"panel", UiKit.box("bar", 8))
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)
	for id: String in TABS:
		var page := HFlowContainer.new()
		page.visible = false
		page.add_theme_constant_override(&"h_separation", 8)
		page.add_theme_constant_override(&"v_separation", 8)
		stack.add_child(page)
		_pages[id] = page
		var tab := UiKit.button(TABS[id][0], func() -> void: toggle(id))
		tab.name = id
		tab.icon = AssetRegistry.get_texture(TABS[id][1])
		tab.expand_icon = true
		tab.add_theme_constant_override(&"icon_max_width", 40)
		tab.custom_minimum_size = Vector2(172, 58)
		tab.toggle_mode = true
		row.add_child(tab)
		_tabs[id] = tab
	_build_military()
	_build_policy()
	_connect_bus()

func _connect_bus() -> void:
	EventBus.build_options_changed.connect(func(ids: Array) -> void:
		_build_ids = ids
		_refresh_build())
	EventBus.recruit_options_changed.connect(func(ids: Array) -> void:
		_recruit_ids = ids
		_refresh_recruits())
	EventBus.building_state_changed.connect(_on_building_state)
	EventBus.tech_state_changed.connect(_on_tech_state)
	EventBus.research_progress.connect(func(id: StringName, ratio: float) -> void:
		if _tech_buttons.has(id):
			_tech_buttons[id].text = "%d %%" % roundi(ratio * 100.0))
	EventBus.combat_state_changed.connect(_on_combat_state)
	EventBus.policy_changed.connect(_on_policy)
	EventBus.market_available.connect(_on_market)

## Oeffnet bzw. schliesst eine Seite der Schublade.
func toggle(id: String) -> void:
	_open = "" if _open == id else id
	for key: String in _pages:
		_pages[key].visible = key == _open
		_tabs[key].set_pressed_no_signal(key == _open)
	_panel.visible = _open != ""
	_scroll.scroll_vertical = 0
	if _open != "":
		_refresh_costs()
		EventBus.tutorial_action.emit(TABS[id][2])

func close() -> void:
	if _open != "":
		toggle(_open)

## Neues Spiel oder Spielstand: der Controller sendet gleich alles neu.
func reset() -> void:
	close()
	stock.clear()
	_worker_labels.clear()
	_tech_status.clear()
	_tech_buttons.clear()
	UiKit.clear(_pages["TabWorkers"])
	UiKit.clear(_pages["TabResearch"])

## Bestand geaendert: Preise der offenen Seite neu einfaerben — aber nur, wenn
## etwas bezahlbar oder unbezahlbar wurde. Sonst wuerden Karten und Hilfetexte
## bei jedem Zug unter dem Mauszeiger ausgetauscht.
func set_stock(id: StringName, amount: int) -> void:
	var before := _affordable_mask()
	stock[id] = amount
	if _affordable_mask() != before:
		_refresh_costs()

## Antwort im Dialog bezahlbar? (Bedingung "stock_at_least" oder keine.)
func can_afford(requires: Dictionary) -> bool:
	return requires.is_empty() or int(stock.get(StringName(requires["resource"]), 0)) >= int(requires["amount"])

func _affordable_mask() -> Array:
	var mask: Array = []
	var defs: Dictionary = {"TabBuild": Database.buildings, "TabMilitary": Database.units,
		"TabResearch": Database.techs}.get(_open, {})
	for id in defs:
		var cost: Dictionary = defs[id].get("cost", {})
		for res in cost:
			mask.append(int(stock.get(StringName(res), 0)) >= int(cost[res]))
	return mask

func _refresh_costs() -> void:
	match _open:
		"TabBuild": _refresh_build()
		"TabMilitary": _refresh_recruits()
		"TabResearch": _refresh_research()

## Karte mit Bild, Name und Preis (Bauen, Truppen).
func _card(id: String, image: StringName, title: String, cost: Dictionary, tooltip: String, action: Callable) -> Button:
	var card := UiKit.button("", action, tooltip)
	card.name = "Card_%s" % id
	card.custom_minimum_size = Vector2(142, 168)
	var ok := UiKit.affordable(cost, stock)
	var frames := {"normal": "card" if ok else "card_off", "hover": "card_hover", "pressed": "card_hover", "disabled": "card_off"}
	for state: String in frames:
		card.add_theme_stylebox_override(state, UiKit.box(frames[state], 6))
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 0)
	card.add_child(column)
	var picture := UiKit.icon(image, Vector2(120, 86))
	picture.modulate.a = 1.0 if ok else 0.55
	column.add_child(picture)
	var name_label := UiKit.text(title, 19)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.add_theme_constant_override(&"line_spacing", -5)
	column.add_child(name_label)
	column.add_child(UiKit.cost_row(cost, stock))
	return card

func _refresh_build() -> void:
	var page: Container = _pages["TabBuild"]
	UiKit.clear(page)
	for id: StringName in _build_ids:
		var def := Database.get_building_def(id)
		page.add_child(_card(String(id), StringName("building_%s" % id), def.get("display_name", ""),
			def.get("cost", {}), building_tooltip(def), func() -> void: EventBus.build_mode_selected.emit(id)))
	page.add_child(_card("demolish", &"ui_demolish", "Abreissen", {},
		"Reisst ein Gebäude ab. Die Hälfte des Materials kommt zurück.",
		func() -> void: EventBus.demolish_mode_selected.emit()))

## Erklaerung eines Gebaeudes, aus den Daten zusammengesetzt.
static func building_tooltip(def: Dictionary) -> String:
	var lines: Array = [def.get("display_name", "")]
	if def.has("description"):
		lines.append(def["description"])
	if int(def.get("housing_capacity", 0)) > 0:
		lines.append("Wohnraum für %d Leute" % int(def["housing_capacity"]))
	if def.has("produces"):
		lines.append("Jeder Arbeiter liefert je Arbeitsgang: %s" % UiKit.amounts({def["produces"]: def.get("production_per_tick", 0)}))
	if def.has("consumes"):
		lines.append("Verbraucht dafür: %s" % UiKit.amounts(def["consumes"]))
	if int(def.get("max_workers", 0)) > 0:
		lines.append("Arbeitsplätze: %d" % int(def["max_workers"]))
	if def.has("ranged"):
		lines.append("Schiesst auf Feinde, sobald Bogenschiessen erforscht ist")
	var placement: Dictionary = def.get("placement", {})
	var biomes: Array = []
	for biome in placement.get("biomes", []):
		biomes.append(Database.biomes.get(biome, {}).get("display_name", biome))
	if not biomes.is_empty():
		lines.append("Untergrund: %s" % ", ".join(biomes))
	if placement.get("on_feature", "") == "rock":
		lines.append("Muss auf einem Felsen stehen")
	if placement.has("near"):
		lines.append("Braucht Bäume in der Nähe")
	if placement.has("near_biome"):
		lines.append("Braucht Wasser in der Nähe")
	if not def.get("cost", {}).is_empty():
		lines.append("Kosten: %s" % UiKit.amounts(def["cost"]))
	return "\n".join(lines)

func _on_building_state(id: StringName, workers: int, max_workers: int) -> void:
	if max_workers <= 0:  # letztes Gebaeude dieses Typs abgerissen
		if _worker_labels.has(id):
			var old: Node = _worker_labels[id].get_meta("row")
			old.get_parent().remove_child(old)
			old.queue_free()
			_worker_labels.erase(id)
		return
	if not _worker_labels.has(id):
		_add_worker_row(id)
	_worker_labels[id].text = "%d / %d" % [workers, max_workers]

func _add_worker_row(id: StringName) -> void:
	var def := Database.get_building_def(id)
	var row := _row(382)
	row.tooltip_text = building_tooltip(def)
	var line: HBoxContainer = row.get_child(0)
	line.add_child(UiKit.icon(StringName("building_%s" % id), Vector2(60, 54)))
	line.add_child(UiKit.text(def.get("display_name", String(id)), 21))
	line.add_child(_step_button("−", "Minus_%s" % id, func() -> void: EventBus.worker_change_requested.emit(id, -1)))
	var count := UiKit.label("", 23, UiKit.INK, true)
	count.custom_minimum_size.x = 56
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.set_meta("row", row)
	line.add_child(count)
	line.add_child(_step_button("+", "Plus_%s" % id, func() -> void: EventBus.worker_change_requested.emit(id, 1)))
	_pages["TabWorkers"].add_child(row)
	_worker_labels[id] = count

func _row(width: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override(&"panel", UiKit.box("card", 8))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)
	return panel

func _step_button(text: String, node_name: String, action: Callable) -> Button:
	var b := UiKit.button(text, action)
	b.name = node_name
	b.custom_minimum_size = Vector2(44, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _on_tech_state(id: StringName, status: StringName) -> void:
	_tech_status[id] = status
	if not _research_dirty:  # der Controller meldet alle Techniken nacheinander
		_research_dirty = true
		_refresh_research.call_deferred()

## Forschung: erst Machbares, dann Gesperrtes, zuletzt Erforschtes.
func _refresh_research() -> void:
	_research_dirty = false
	var page: Container = _pages["TabResearch"]
	UiKit.clear(page)
	_tech_buttons.clear()
	for wanted in [Research.STATUS_RESEARCHING, Research.STATUS_AVAILABLE, Research.STATUS_LOCKED, Research.STATUS_RESEARCHED]:
		for id: StringName in _tech_status:
			if _tech_status[id] == wanted:
				page.add_child(_tech_row(id, wanted))

func _tech_row(id: StringName, status: StringName) -> Control:
	var def := Database.get_tech_def(id)
	var row := _row(382)
	row.name = "Tech_%s" % id
	var line: HBoxContainer = row.get_child(0)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(UiKit.label(def.get("display_name", String(id)), 22, UiKit.INK, true))
	var unlocks: Array = []
	for building in def.get("unlocks", {}).get("buildings", []):
		unlocks.append(Database.get_building_def(StringName(building)).get("display_name", building))
	for unit in Database.units:
		if String(Database.units[unit].get("requires_tech", "")) == String(id):
			unlocks.append(Database.units[unit].get("display_name", unit))
	if def.has("effect_text"):
		unlocks.append(def["effect_text"])
	column.add_child(UiKit.text(", ".join(unlocks), 18, UiKit.INK_SOFT))
	line.add_child(column)
	if status == Research.STATUS_RESEARCHED:
		line.add_child(UiKit.label("Erforscht", 20, UiKit.GREEN, true))
	elif status == Research.STATUS_LOCKED:
		var needed: Array = []
		for other in def.get("prerequisites", []):
			if _tech_status.get(StringName(other)) != Research.STATUS_RESEARCHED:
				needed.append(Database.get_tech_def(StringName(other)).get("display_name", other))
		row.modulate = Color(1, 1, 1, 0.72)
		var reason := "Braucht %s" % ", ".join(needed)
		if needed.is_empty():
			reason = "Kommt erst: %s" % Scenario.EPOCHS[int(def.get("epoch", 1)) - 1]
		var hint := UiKit.text(reason, 18, UiKit.RED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(hint)
	else:
		var side := VBoxContainer.new()
		side.add_theme_constant_override(&"separation", 2)
		side.add_child(UiKit.cost_row(def.get("cost", {}), stock))
		var b := UiKit.button("Erforschen", func() -> void: EventBus.research_requested.emit(id),
			"Kosten: %s\nDauer: %d Züge" % [UiKit.amounts(def.get("cost", {})), int(def.get("duration_ticks", 0)) * research_factor])
		b.disabled = status == Research.STATUS_RESEARCHING
		if b.disabled:
			b.text = "läuft"
			_tech_buttons[id] = b
		side.add_child(b)
		line.add_child(side)
	return row

func _build_military() -> void:
	var page: Container = _pages["TabMilitary"]
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 300
	_keep_label = UiKit.text("", 21)
	_army_label = UiKit.text("", 21)
	_stance_button = UiKit.button("Angriff!", func() -> void: EventBus.stance_toggle_requested.emit(),
		"Wache: Eure Truppen sichern den Bergfried.\nAngriff: Alle ziehen zum feindlichen Bergfried.")
	info.add_child(_keep_label)
	info.add_child(_army_label)
	info.add_child(_stance_button)
	info.add_child(UiKit.text("Truppe anklicken, dann Ziel anklicken: So schickt Ihr sie auf Posten.", 18, UiKit.INK_SOFT))
	page.add_child(info)
	_recruit_box = HFlowContainer.new()
	_recruit_box.custom_minimum_size.x = 860
	page.add_child(_recruit_box)

func _refresh_recruits() -> void:
	UiKit.clear(_recruit_box)
	for id: StringName in _recruit_ids:
		var def := Database.get_unit_def(id)
		var tooltip := "%s\nLeben %d · Angriff %d · Rüstung %d · Reichweite %d\nBraucht einen freien Wohnplatz." % [
			def.get("display_name", ""), int(def.get("hp", 0)), int(def.get("attack", 0)),
			int(def.get("defense", 0)), int(def.get("attack_range", 1))]
		var card := _card(String(id), StringName("unit_%s" % id), def.get("display_name", ""), def.get("cost", {}),
			tooltip, func() -> void: EventBus.recruit_requested.emit(id))
		card.disabled = _combat_over
		_recruit_box.add_child(card)

func _on_combat_state(snapshot: Dictionary) -> void:
	var own: Dictionary = snapshot["keeps"][&"player"]
	var enemy: Dictionary = snapshot["keeps"][&"enemy"]
	_keep_label.text = "Euer Bergfried: %d / %d\nFeindlicher Bergfried: %d / %d" % [
		own["hp"], own["max_hp"], enemy["hp"], enemy["max_hp"]]
	var soldiers := 0
	for unit in snapshot["units"]:
		if unit["faction"] == &"player":
			soldiers += 1
	var assault: bool = snapshot["stance"] == &"assault"
	_army_label.text = "Soldaten: %d, %s" % [soldiers, "im Angriff" if assault else "auf Wache"]
	_stance_button.text = "Zurückziehen" if assault else "Angriff!"
	var over: bool = snapshot["status"] != &"active"
	_stance_button.disabled = over
	if over != _combat_over:
		_combat_over = over
		_refresh_recruits()

func _build_policy() -> void:
	var rows: Array = [
		["ration", "Rationen", "Mehr Brot hebt die Laune, leert aber den Speicher.", EventBus.ration_change_requested],
		["work", "Arbeitszeit", "Lange Tage bringen mehr Ertrag und schlechtere Laune.", EventBus.work_change_requested],
		["tax", "Steuern", "Steuern bringen Gold und kosten Zuneigung.", EventBus.tax_change_requested],
	]
	for entry: Array in rows:
		var row := _row(382)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.get_child(0).add_child(column)
		var line := HBoxContainer.new()
		var value := UiKit.text("", 22)
		line.add_child(value)
		var change: Signal = entry[3]
		line.add_child(_step_button("−", "Minus_%s" % entry[0], func() -> void: change.emit(-1)))
		line.add_child(_step_button("+", "Plus_%s" % entry[0], func() -> void: change.emit(1)))
		column.add_child(line)
		column.add_child(UiKit.text(entry[2], 18, UiKit.INK_SOFT))
		_pages["TabPolicy"].add_child(row)
		_policy_labels[entry[0]] = value
	_productivity_label = UiKit.label("", 22, UiKit.INK, true)
	_pages["TabPolicy"].add_child(_productivity_label)

func _on_policy(ration: int, work: int, tax: int, productivity: float) -> void:
	_policy_labels["ration"].text = "%s Rationen" % _RATIONS[ration]
	_policy_labels["work"].text = "%s Arbeitszeit" % _WORK[work]
	_policy_labels["tax"].text = "%s Steuern" % _TAXES[tax]
	_productivity_label.text = "Arbeitsleistung: %d %%" % roundi(productivity * 100.0)

func _on_market(available: bool) -> void:
	_tabs["TabMarket"].visible = available
	if not available:
		if _open == "TabMarket":
			close()
		return
	var page: Container = _pages["TabMarket"]
	if page.get_child_count() > 0:
		return
	for id: String in Database.resources:
		var price := int(Database.resources[id].get("price", 0))
		if price > 0:
			page.add_child(_trade_row(StringName(id), price))

func _trade_row(id: StringName, price: int) -> Control:
	var row := _row(382)
	var line: HBoxContainer = row.get_child(0)
	line.add_child(UiKit.icon(StringName("resource_%s" % id)))
	line.add_child(UiKit.text(UiKit.resource_name(String(id)), 21))
	line.add_child(UiKit.label("je %d" % price, 18, UiKit.INK_SOFT))
	line.add_child(UiKit.button("−%d" % _TRADE_LOT, func() -> void: EventBus.trade_requested.emit(id, -_TRADE_LOT),
		"%d verkaufen, bringt %d Gold" % [_TRADE_LOT, _TRADE_LOT * price]))
	line.add_child(UiKit.button("+%d" % _TRADE_LOT, func() -> void: EventBus.trade_requested.emit(id, _TRADE_LOT),
		"%d kaufen, kostet %d Gold" % [_TRADE_LOT, _TRADE_LOT * price * 2]))
	return row
