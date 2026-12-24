extends SceneTree
## Automatischer Kampagnendurchlauf mit gemessener Spielzeit:
##   Godot --headless --path . --script res://tools/play_campaign.gd -- [kap_01,kap_02,...] [Antwort 0..2]
## Ohne Kapitelliste laeuft die ganze Kampagne auf einer durchgehenden Siedlung.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var database := root.get_node("Database")
	var controller: Node = load("res://scripts/game/game_controller.gd").new()
	controller.campaign_save_path = "user://bot_campaign_%d.json" % OS.get_process_id()
	root.add_child(controller)
	controller._timer.stop()
	var bot: RefCounted = load("res://tools/campaign_bot.gd").new()
	bot.c = controller
	bot.choice = int(args[1]) if args.size() > 1 else 0
	var chapters: Array = database.campaign["chapters"].map(func(ch: Dictionary) -> String: return ch["id"])
	var wanted: Array = Array(args[0].split(",")) if args.size() > 0 and args[0] != "" else chapters
	var total := 0
	var failed := false
	for id: String in chapters:
		if not wanted.has(id):
			controller._campaign.complete(id)  # nur freischalten, Start laut Szenario
			continue
		var started := Time.get_ticks_msec()
		var r: Dictionary = bot.play_chapter(id)
		total += r["ticks"]
		failed = failed or not r["ok"]
		print("%s %s %5.1f min  Ziele %s  Bewohner %d  Laune %d  Heer %d  Bergfried min %d%%  Auftraege %d  (%d ms)" % [
			id, "geschafft" if r["ok"] else "GESCHEITERT an «%s» (%s) %s" % [r["goal"], r["status"], r["stock"]], r["ticks"] / 60.0,
			r["goals"].map(func(g: Array) -> int: return g[1]), r["population"], r["mood"], r["soldiers"],
			roundi(r["min_keep"] * 100), r["quests"], Time.get_ticks_msec() - started])
		if not r["ok"]:
			break
	print("Gesamt: %.1f Stunden bei Tempo 1x, Entscheidungen: %s" % [total / 3600.0, controller._flags.keys()])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(controller.campaign_save_path))
	quit(1 if failed else 0)
