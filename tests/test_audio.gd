extends RefCounted
## Ton: jede verwendete Datei ist da, die Musik passt zur Lage, Lautstaerken bleiben erhalten.

func run() -> Array:
	var failures: Array = []
	var ids: Dictionary = {}
	for group in ["music", "ambience"]:
		for id in Database.audio[group].values():
			ids[id] = true
	var pattern := RegEx.create_from_string("&\"(sfx_[a-z]+)\"")
	for path in ["res://scripts/game/game_controller.gd", "res://scripts/game/game_audio.gd"]:
		for hit in pattern.search_all(FileAccess.get_file_as_string(path)):
			ids[hit.get_string(1)] = true
	if ids.size() < 20:
		failures.append("Nur %d Klaenge gefunden" % ids.size())
	for id: String in ids:
		if not ResourceLoader.exists("res://assets/audio/%s.ogg" % id):
			failures.append("Klangdatei fehlt: %s" % id)

	var audio := GameAudio.new()
	if audio.music_id() != &"music_title" or audio.ambience_id() != &"":
		failures.append("Auf dem Titelbild laeuft nicht die Titelmusik")
	audio._playing = true
	for epoch: String in Scenario.EPOCHS:
		audio._epoch = epoch
		if not Database.audio["music"].has(epoch) or audio.music_id() != StringName(Database.audio["music"][epoch]):
			failures.append("Keine eigene Musik fuer: %s" % epoch)
	var keeps := {CombatSystem.FACTION_PLAYER: {"cell": Vector2i.ZERO}}
	var enemy := {"id": 1, "type_id": &"raider", "faction": CombatSystem.FACTION_ENEMY, "hp": 5, "attack_range": 1}
	audio._on_combat_state({"keeps": keeps, "units": [enemy.merged({"cell": Vector2i(40, 0)})]})
	if audio.music_id() == &"music_battle":
		failures.append("Schlachtmusik trotz weit entfernter Feinde")
	audio._on_combat_state({"keeps": keeps, "units": [enemy.merged({"cell": Vector2i(5, 5)})]})
	if audio.music_id() != &"music_battle":
		failures.append("Keine Schlachtmusik bei Feinden vor dem Tor")
	audio._night = true
	var night := audio.ambience_id()
	audio._weather = &"rain"
	if night != &"amb_night" or audio.ambience_id() != &"amb_rain":
		failures.append("Umgebungsgeraeusche passen nicht zu Tageszeit und Wetter")
	audio.free()

	var path := "user://test_settings.cfg"
	var before := GameAudio.volume(&"Musik")
	GameAudio.set_volume(&"Musik", 0.35)
	GameAudio.save_volumes(path)
	GameAudio.set_volume(&"Musik", 0.0)
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Musik")):
		failures.append("Regler auf null ist nicht stumm")
	GameAudio.load_volumes(path)
	if not is_equal_approx(GameAudio.volume(&"Musik"), 0.35):
		failures.append("Lautstaerke nach dem Laden falsch: %f" % GameAudio.volume(&"Musik"))
	GameAudio.set_volume(&"Musik", before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return failures
