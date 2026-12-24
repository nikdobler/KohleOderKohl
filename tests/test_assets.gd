extends RefCounted
## Jede in den Daten verwendete Grafik-ID hat eine echte Bilddatei (kein Platzhalter).

func run() -> Array:
	var failures: Array = []
	var ids: Dictionary = {&"ui_demolish": true, &"feature_tree_young": true, &"feature_waterfall": true,
		&"feature_rock_wet": true, &"feature_signpost": true, &"building_gate_x": true, &"building_gate_y": true}
	for source: Dictionary in [Database.buildings, Database.units, Database.resources]:
		for id in source:
			ids[StringName(source[id].get("icon", ""))] = true
	for id in Database.buildings:
		for prop in Database.buildings[id].get("props", []):
			ids[StringName("feature_%s" % prop)] = true
	for type: Dictionary in Database.settlement_types["types"].values():
		for building in type["building_variants"]:
			if type["display_name"] == "Kernland" and building != "house":
				continue  # noch offen, siehe assets_gebaeudevarianten.md
			for variant in type["building_variants"][building]:
				ids[StringName("building_%s_%s" % [building, variant])] = true
	for tab: Array in Drawer.TABS.values():
		ids[tab[1]] = true
	for id in ["home", "mood", "log", "menu"]:
		ids[StringName("ui_%s" % id)] = true
	for id in Database.animals:
		ids[StringName("animal_%s" % id)] = true
	for biome in Database.biomes.values():
		for channel in ["features", "decor"]:
			for id in biome.get(channel, {}):
				if biome[channel][id] > 0.0:
					ids[StringName("feature_%s" % id)] = true
		for id in biome.get("mountains", []):
			ids[StringName("feature_%s" % id)] = true
	for base in Database.feature_variants:
		for variant in Database.feature_variants[base]:
			ids[StringName("feature_%s" % variant)] = true
	for dialogue in Database.dialogues.values():
		var npc: Dictionary = dialogue["npc"]
		ids[StringName(npc.get("icon", "npc_%s" % npc.get("id", "")))] = true
	for mask in 16:
		ids[StringName("building_wall_%d" % mask)] = true
		ids[StringName("tile_bridge_%d" % mask)] = true
	for id in Database.units:
		var fight := "shoot" if int(Database.units[id].get("attack_range", 1)) > 1 else "attack"
		for state in ["idle", "walk", fight, "die"]:
			for facing in ["down", "up"]:
				ids[StringName("unit_%s_%s_%s" % [id, state, facing])] = true
	for id in ids:
		if not ResourceLoader.exists("res://assets/%s.png" % id):
			failures.append("Bild fehlt: %s" % id)
	return failures
