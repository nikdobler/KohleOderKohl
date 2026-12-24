class_name WorldMap
extends RefCounted
## WorldMap — deterministische, UNENDLICHE Kartengenerierung (M4, M-Unendlich).
##
## Reine, headless testbare Logik ohne Rendering. Jede Zelle der grenzenlosen
## Welt ist eine reine Funktion aus Seed + Koordinate: Biome aus Simplex-Noise,
## Merkmale/Dekor aus koordinatenbasierten Wuerfel-Kanaelen. Es gibt KEINE
## Zell-Arrays mehr — alles wird on demand berechnet, deshalb braucht der
## Spielstand weiterhin nur Seed + Startgroesse (kein Delta-Save noetig:
## das Gelaende wird von Gameplay nie veraendert).
##
## Fluesse sind die Ausnahme: ihr Lauf (Quelle -> See) braucht Nachbarschaft.
## Sie werden je RIVER_REGION x RIVER_REGION grosser, weltfest verankerter
## Region einmalig berechnet und gecacht — deterministisch und unabhaengig
## davon, in welcher Reihenfolge Regionen besucht werden.
##
## [member width]/[member height] beschreiben nur noch das STARTGEBIET
## (Bauplatz-Suche ab Zentrum, Kamera-Start, Ambient-Streuung) — gespielt,
## gebaut und gelaufen werden darf ueberall.

## Mehrschichtiges Hoehenfeld (M-Landschaft): eigene Noise-Kanaele mit Seed-
## Offsets (kollidieren NICHT mit den Feature/Decor-Hash-Kanaelen). Kontinent/
## Meer niederfrequent, Ridged-Kanal fuer zusammenhaengende Bergkaemme, dazu
## rollende Huegel, Kuestendetail und ein Feuchte-Kanal.
const SEED_CONT: int = 0
const SEED_HILL: int = 1000
const SEED_RIDGE: int = 2000
const SEED_MOIST: int = 3000
const SEED_DETAIL: int = 4000
const NOISE_CONT_FREQ: float = 0.006    # Kontinent/Meer (~166 Zellen Wellenlaenge)
const NOISE_HILL_FREQ: float = 0.030    # rollende Huegel
const NOISE_RIDGE_FREQ: float = 0.012   # Bergkaemme (ridged, ~40 Zellen Segmente)
const NOISE_MOIST_FREQ: float = 0.008   # Feuchte
const NOISE_DETAIL_FREQ: float = 0.090  # Kuestenrauheit
const HILL_W: float = 0.28
const RIDGE_W: float = 0.90
const DETAIL_W: float = 0.05
## Huegel-Gewicht im FLIESSFELD der Fluesse (kleiner als HILL_W, ohne Detail):
## der Kontinent-Gradient dominiert -> Baeche pooolen nicht in jeder Huegeldelle,
## sondern fliessen lang bis zum Meer. Rendering/Biom nutzen weiter get_elevation.
const FLOW_HILL_W: float = 0.12
## Grat-Kanal nur auf der Kontinent-Hochzone freischalten (weiche Maske) ->
## Kaemme liegen als zusammenhaengende Wirbelsaeule, nicht verstreut.
const MASK_LO: float = 0.15
const MASK_HI: float = 0.50

## Biom-Zonierungsschwellen auf der Hoehe h (kalibriert per Sampling, siehe
## Kommentar am Ende) und auf der Feuchte m. Ersetzen die alten noise_max-Baender.
const SEA_LEVEL: float = -0.18
const COAST_HI: float = -0.10
const LOWLAND_HI: float = 0.22
const HILL_HI: float = 0.60
const HIGH_HI: float = 1.05
const MOIST_WET: float = 0.12
const MOIST_DRY: float = -0.30  # Wueste/Heide nur im trockensten Bereich (selten)

## Flusssystem (M-Landschaft M2): Gebirgsbaeche verfolgen den Steilst-Abstieg
## des Hoehenfelds bis ins Meer, bilden Seen in Senken und werden abwaerts
## breiter. Je RIVER_REGION-Quadrat gecacht.
const RIVER_REGION: int = 128
## Maximale Trace-Laenge (Abstiegsschritte + Seezellen). MUSS < RIVER_REGION
## sein, damit RIVER_HALO = 1 genuegt: ein Fluss verlaesst seine Quell-Region um
## hoechstens MAX_TRACE Zellen -> nur die 3x3-Nachbarregionen koennen eine in R
## eintretende Quelle liefern. RIVER_HALO = ceil(MAX_TRACE/RIVER_REGION) — diese
## Invariante NICHT brechen (sonst uebersehene Fluesse -> nicht reproduzierbar).
const MAX_TRACE: int = 110
const RIVER_HALO: int = 1
const RIVERS_PER_REGION: int = 8      # weniger Quellen, dafuer lange Laeufe
const RIVER_SOURCE_MIN: float = 0.60  # Quellen nur aus Hochlagen (Kaemme)
const RIVER_SOURCE_SPACING: int = 20
const LAKE_MAX: int = 18              # max. geflutete Zellen je abflussloser Senke
const LAKE_DEPTH: float = 0.05        # Flut-Hub ueber der Pit-Hoehe
const WIDEN_EVERY: int = 28           # Zellen je Breitenstufe (Bach -> Fluss)
const MAX_WIDTH: int = 4
## Ab diesem Hoehenabfall zum Wassergruppen-Nachbarn gilt eine Flusszelle als Wasserfall.
const WATERFALL_DROP: float = 0.12

var seed_value: int = 0
var width: int = 0   # Startgebiet (nicht: Weltgrenze)
var height: int = 0

var _biome_defs: Array = []   # [{id, features, decor}] (noise_max deprecated)
var _passable_biomes: Dictionary = {}  # Biom-ID -> bool (Standard: begehbar)
var _noise_cont: FastNoiseLite   # Kontinent/Meer (niederfrequent)
var _noise_hill: FastNoiseLite   # rollende Huegel
var _noise_ridge: FastNoiseLite  # Bergkaemme (ridged)
var _noise_detail: FastNoiseLite # Kuestenrauheit
var _noise_moist: FastNoiseLite  # Feuchte
var _river_regions: Dictionary = {}  # Regions-Koordinate -> {Zelle: {width, lake}}
var _region_sources: Dictionary = {}  # Regions-Koordinate -> [Quell-Weltzellen] (Cache)

## Initialisiert die Welt. [param biome_defs] ist das rohe JSON-Dictionary aus
## biomes.json; die Reihenfolge der Eintraege bestimmt die Noise-Zuordnung.
## [param p_width]/[param p_height] definieren nur das Startgebiet.
func generate(p_seed: int, p_width: int, p_height: int, biome_defs: Dictionary) -> void:
	seed_value = p_seed
	width = p_width
	height = p_height
	_biome_defs = _typed_biome_defs(biome_defs)
	_river_regions.clear()
	_region_sources.clear()
	_noise_cont = _make_noise(SEED_CONT, NOISE_CONT_FREQ, false)
	_noise_hill = _make_noise(SEED_HILL, NOISE_HILL_FREQ, false)
	_noise_ridge = _make_noise(SEED_RIDGE, NOISE_RIDGE_FREQ, true)
	_noise_detail = _make_noise(SEED_DETAIL, NOISE_DETAIL_FREQ, false)
	_noise_moist = _make_noise(SEED_MOIST, NOISE_MOIST_FREQ, false)

## Ein Noise-Kanal mit Seed-Offset; [param ridged] fuer zusammenhaengende Kaemme.
func _make_noise(seed_offset: int, freq: float, ridged: bool) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value + seed_offset
	n.frequency = freq
	if ridged:
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		n.fractal_octaves = 4
	return n

## Biom einer Zelle — ueberall definiert (M-Unendlich: keine Kartengrenze).
## Aus Hoehe UND Feuchte (M-Landschaft), nicht mehr aus einem Rauschband.
func get_biome(cell: Vector2i) -> StringName:
	if _noise_cont == null:
		return &""
	return _pick_biome2(get_elevation(cell), get_moisture(cell))

## Ressourcen-Merkmal einer Zelle (&"" = keines) — ueberall definiert.
func get_feature(cell: Vector2i) -> StringName:
	return _roll_feature(cell.x, cell.y, _growth_biome(cell))

## Rein dekoratives Gruenzeug einer Zelle (&"" = keines). Hat KEINE
## Spielwirkung; nur auf merkmalfreien Zellen (belebt kahle Flaechen).
func get_decor(cell: Vector2i) -> StringName:
	if get_feature(cell) != &"":
		return &""
	return _roll_decor(cell.x, cell.y, _growth_biome(cell))

## Biom, das den Bewuchs bestimmt: Fluesse und Seen wie offenes Wasser.
func _growth_biome(cell: Vector2i) -> StringName:
	return &"water" if is_river(cell) else get_biome(cell)

## Hoehe einer Zelle aus dem mehrschichtigen Feld (M-Landschaft): Kontinent-Basis
## + Huegel + Grat (nur auf der Hochzone via weicher Maske) + Kuestendetail.
## Ueberall definiert; nur intern genutzt (Biomwahl, Fluesse, Wasserfall).
func get_elevation(cell: Vector2i) -> float:
	if _noise_cont == null:
		return 0.0
	var base := _noise_cont.get_noise_2d(cell.x, cell.y)
	var hills := _noise_hill.get_noise_2d(cell.x, cell.y)
	var ridge := _noise_ridge.get_noise_2d(cell.x, cell.y)
	var detail := _noise_detail.get_noise_2d(cell.x, cell.y)
	var mask := smoothstep(MASK_LO, MASK_HI, base)
	return base + HILL_W * hills + RIDGE_W * mask * ridge + DETAIL_W * detail

## Feuchte einer Zelle (M-Landschaft): eigener niederfrequenter Kanal, steuert
## Vegetation (Wald/Moor/Grasland/Heide/Wueste).
func get_moisture(cell: Vector2i) -> float:
	if _noise_moist == null:
		return 0.0
	return _noise_moist.get_noise_2d(cell.x, cell.y)

## Geglaettetes FLIESSFELD fuer die Fluss-Wegfindung (M2): wie get_elevation,
## aber mit geringerem Huegel-Gewicht und ohne Kuestendetail -> der Kontinent-
## Gradient dominiert, sodass Baeche weit bis ins Meer laufen statt in jeder
## kleinen Delle zu versickern. Berge (Grat) bleiben als Barriere erhalten.
func _flow_elevation(cell: Vector2i) -> float:
	var base := _noise_cont.get_noise_2d(cell.x, cell.y)
	var hills := _noise_hill.get_noise_2d(cell.x, cell.y)
	var ridge := _noise_ridge.get_noise_2d(cell.x, cell.y)
	var mask := smoothstep(MASK_LO, MASK_HI, base)
	return base + FLOW_HILL_W * hills + RIDGE_W * mask * ridge

## Kompatibilitaets-Aliase (M17): seit M-Unendlich ist die ganze Welt
## "peekbar" — get_* und peek_* sind identisch.
func peek_biome(cell: Vector2i) -> StringName:
	return get_biome(cell)

func peek_decor(cell: Vector2i) -> StringName:
	return get_decor(cell)

## Fluss-/Seedaten einer Zelle (oder null): {width:int, lake:bool}. Die Region
## wird lazy berechnet und gecacht.
func _river_data(cell: Vector2i) -> Variant:
	var region := Vector2i(floori(cell.x / float(RIVER_REGION)), floori(cell.y / float(RIVER_REGION)))
	if not _river_regions.has(region):
		_river_regions[region] = _compute_rivers(region)
	return _river_regions[region].get(cell)

## Ist die Zelle Teil eines Flusses ODER Sees? (beide unbegehbar, Wassergruppe)
func is_river(cell: Vector2i) -> bool:
	return _river_data(cell) != null

## Breitenstufe der Flusszelle (1..MAX_WIDTH; 0 = keine). Fuer variable Renderung.
func river_width(cell: Vector2i) -> int:
	var d: Variant = _river_data(cell)
	return int(d["width"]) if d != null else 0

## Ist die Zelle Teil eines Sees (nicht eines fliessenden Flusses)? Rendert als
## offene Wasserflaeche statt als Flusskanal.
func is_lake(cell: Vector2i) -> bool:
	var d: Variant = _river_data(cell)
	return d != null and d["lake"]

## 4-Bit-Kantenmaske fuer Autotiling (§8.3): welche der vier Iso-Seitennachbarn
## zur "Wassergruppe" (Wasser ODER Fluss) gehoeren. Gesetztes Bit = Innenkante
## (nahtloser Uebergang), geloeschtes Bit = Uferkante.
## Bit 1 = oben-rechts (0,-1), 2 = unten-rechts (1,0), 4 = unten-links (0,1),
## 8 = oben-links (-1,0) — passend zur Diamant-Kachel (DIAMOND_DOWN).
func water_edge_mask(cell: Vector2i) -> int:
	var mask := 0
	if _is_water_group(cell + Vector2i(0, -1)): mask |= 1
	if _is_water_group(cell + Vector2i(1, 0)): mask |= 2
	if _is_water_group(cell + Vector2i(0, 1)): mask |= 4
	if _is_water_group(cell + Vector2i(-1, 0)): mask |= 8
	return mask

## Gehoert die Zelle zur Wassergruppe (See oder Fluss)?
func _is_water_group(cell: Vector2i) -> bool:
	return get_biome(cell) == &"water" or is_river(cell)

## Uferzelle? (begehbares Land direkt neben Wasser oder Fluss — fuer Sandbaenke
## und nasse Uferdeko. Sumpf/Wasser/Fluss selbst sind KEIN Ufer.)
func is_bank(cell: Vector2i) -> bool:
	if not is_walkable(cell):
		return false
	for dir in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		if _is_water_group(cell + dir):
			return true
	return false

## Wasserfall? (Flusszelle mit steilem Abfall zu einem Wassergruppen-Nachbarn.)
func is_waterfall(cell: Vector2i) -> bool:
	if not is_river(cell):
		return false
	var here := get_elevation(cell)
	for dir in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var n: Vector2i = cell + dir
		if _is_water_group(n) and here - get_elevation(n) > WATERFALL_DROP:
			return true
	return false

## Ufer-Wasserzelle? (Wasser mit mindestens einem Nicht-Wasser-Nachbarn.)
## Rendert als Flachwasser; Wasser ohne Landnachbar als Tiefwasser.
func is_water_shore(cell: Vector2i) -> bool:
	if get_biome(cell) != &"water":
		return false
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if get_biome(cell + dir) != &"water":
			return true
	return false

## Ist die Zelle fuer Einheiten begehbar? (Biom-Flag "passable", z. B.
## Sumpf/Wasser = false; Fluesse blockieren ebenfalls.) Ueberall definiert.
func is_walkable(cell: Vector2i) -> bool:
	if is_river(cell):
		return false
	return _passable_biomes.get(get_biome(cell), true)

## Alle unbegehbaren Zellen des STARTGEBIETS (Kompatibilitaet fuer feste
## Wegfindungs-Gitter; das wachsende Gitter fragt is_walkable direkt).
func impassable_cells() -> Array:
	var cells: Array = []
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if not is_walkable(cell):
				cells.append(cell)
	return cells

## Mindestabstand zwischen Bauplaetzen (Chebyshev), damit Gebaeude nicht
## aneinanderkleben.
const SLOT_SPACING: int = 2

## Deterministische Bauplaetze: freie Zellen (ohne Merkmal) mit Mindestabstand,
## ringfoermig vom Zentrum des Startgebiets nach aussen. Stabil: die ersten N
## Plaetze aendern sich nicht, wenn spaeter mehr angefordert werden.
func building_slots(count: int) -> Array:
	var slots: Array = []
	var center := _land_start_center()
	var radius := 0
	var max_radius := maxi(width, height)
	while slots.size() < count and radius <= max_radius:
		for cell in _ring_cells(center, radius):
			if is_walkable(cell) and get_feature(cell) == &"" and _far_from_all(cell, slots):
				slots.append(cell)
				if slots.size() == count:
					break
		radius += 1
	return slots

## Gibt es das Merkmal im (quadratischen) Umkreis um die Zelle?
func has_feature_near(cell: Vector2i, feature: StringName, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if get_feature(cell + Vector2i(dx, dy)) == feature:
				return true
	return false

## Gibt es das Biom im (quadratischen) Umkreis um die Zelle?
## (M13: z. B. Fischersteg braucht Wasser in der Naehe.)
func has_biome_near(cell: Vector2i, biome: StringName, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if get_biome(cell + Vector2i(dx, dy)) == biome:
				return true
	return false

## Naechste begehbare, merkmalfreie Zelle ab [param target] (ringfoermig,
## deterministisch). Fuer kartenabhaengige Platzierungen wie den
## gegnerischen Bergfried oder Einheiten-Spawns — ueberall in der Welt.
func nearest_free_cell(target: Vector2i) -> Vector2i:
	for radius in maxi(width, height):
		for cell in _ring_cells(target, radius):
			if is_walkable(cell) and get_feature(cell) == &"":
				return cell
	return target

## Land-nahes Startzentrum (M-Landschaft): das geometrische Zentrum kann jetzt
## im Meer oder auf einem Gipfel liegen. Spiralt vom Zentrum zur naechsten
## begehbaren, merkmalfreien Landzelle — bevorzugt gutes Bauland (Grasland/Tal/
## Kueste/Huegel), sonst die naechste begehbare Landzelle. Deterministisch.
func _land_start_center() -> Vector2i:
	var center := Vector2i(width / 2, height / 2)
	var preferred: Array = [&"grassland", &"valley", &"beach", &"hills"]
	var fallback := center
	var found_fallback := false
	for radius in maxi(width, height) * 4:
		for cell in _ring_cells(center, radius):
			if not is_walkable(cell) or get_feature(cell) != &"":
				continue
			if get_biome(cell) in preferred and _has_room(cell):
				return cell
			if not found_fallback:
				fallback = cell
				found_fallback = true
	return fallback

## Zusammenhaengende begehbare Flaeche, die ein Startplatz mindestens braucht.
const START_ROOM: int = 600

## Ist von [param start] aus genug Land zu Fuss erreichbar (keine Kleininsel)?
func _has_room(start: Vector2i) -> bool:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		if queue.size() >= START_ROOM:
			return true
		var current := queue[head]
		head += 1
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next := current + dir
			if not seen.has(next) and is_walkable(next):
				seen[next] = true
				queue.append(next)
	return false

## Haelt die Zelle Mindestabstand zu allen bereits vergebenen Plaetzen?
func _far_from_all(cell: Vector2i, slots: Array) -> bool:
	for other in slots:
		if maxi(absi(cell.x - other.x), absi(cell.y - other.y)) < SLOT_SPACING:
			return false
	return true

## Serialisiert die Welt fuer den Spielstand: nur Seed + Startgroesse.
## Alles andere ist eine reine Funktion daraus (auch besuchte Gegenden —
## deshalb braucht die unendliche Welt keine Chunk-Deltas).
func to_dict() -> Dictionary:
	return {"seed": seed_value, "width": width, "height": height}

## Stellt die Welt aus einem Spielstand wieder her (regeneriert aus Seed).
func from_dict(d: Dictionary, biome_defs: Dictionary) -> void:
	generate(int(d.get("seed", 0)), int(d.get("width", 64)), int(d.get("height", 64)), biome_defs)

## Biom aus Hoehe h und Feuchte m (M-Landschaft): Zonierung Gipfel -> Meer,
## Feuchte verschiebt die Vegetation. Alle IDs existieren in biomes.json.
func _pick_biome2(h: float, m: float) -> StringName:
	if h < SEA_LEVEL:
		return &"water"                                   # zusammenhaengendes Meer
	if h < COAST_HI:
		return &"swamp" if m > MOIST_WET else &"beach"    # Kuestenmoor vs. Sandkueste
	if h < LOWLAND_HI:
		if m < MOIST_DRY:
			return &"desert"                              # trockenes Oedland
		if m > MOIST_WET:
			return &"forest"                              # dichter Wald
		return &"valley" if m > 0.0 else &"grassland"     # lichter Wald vs. Ebene
	if h < HILL_HI:
		if m > MOIST_WET:
			return &"forest"                              # Bergwald
		if m < MOIST_DRY:
			return &"heath"                               # Heide
		return &"hills"                                   # bewaldete Huegel
	if h < HIGH_HI:
		return &"highlands"                               # Fels-Hochland
	return &"snow"                                        # Gipfel

## Merkmal einer Zelle (Baum/Fels): eigener, koordinatenbasierter RNG-Seed, damit
## das Ergebnis unabhaengig von der Zugriffs-Reihenfolge deterministisch ist.
func _roll_feature(x: int, y: int, biome: StringName) -> StringName:
	return _weighted_pick(_biome_densities(biome, &"features"), "%d:%d:%d" % [seed_value, x, y])

## Dekor einer Zelle (Blumen, Gras, Busch ...): eigener RNG-Kanal ("decor:"-Salt),
## damit die Merkmals-Rolls (und deren Tests) unveraendert bleiben.
func _roll_decor(x: int, y: int, biome: StringName) -> StringName:
	return _weighted_pick(_biome_densities(biome, &"decor"), "decor:%d:%d:%d" % [seed_value, x, y])

## Dichten-Dictionary (StringName->Wahrscheinlichkeit) eines Biom-Kanals.
func _biome_densities(biome: StringName, channel: StringName) -> Dictionary:
	for def in _biome_defs:
		if def["id"] == biome:
			return def[channel]
	return {}

## Gewichtete Auswahl aus [param densities]; [param seed_key] macht das Ergebnis
## koordinaten- und kanalstabil. Leere Summe/kein Treffer -> &"".
func _weighted_pick(densities: Dictionary, seed_key: String) -> StringName:
	if densities.is_empty():
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_key)
	var roll := rng.randf()
	var cumulative := 0.0
	for key in densities:
		cumulative += densities[key]
		if roll < cumulative:
			return key
	return &""

const _DIRS4: Array = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Alle Fluss-/Seezellen EINER Region: von den Quellen der Region UND ihrer
## RIVER_HALO-Nachbarregionen (Fluesse queren Grenzen) den Steilst-Abstieg
## verfolgen; nur Zellen der abgefragten Region [param region] behalten.
## Jeder Quell-Trace ist eine reine Funktion des Hoehenfelds -> das Ergebnis
## haengt allein von Seed + Region ab (reihenfolge- und kartengroessenunabhaengig).
func _compute_rivers(region: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	for dy in range(-RIVER_HALO, RIVER_HALO + 1):
		for dx in range(-RIVER_HALO, RIVER_HALO + 1):
			for source in _sources_for_region(region + Vector2i(dx, dy)):
				_trace_river(source, region, out)
	return out

## Quellen einer Region (Cache): hohe Kammzellen (h >= RIVER_SOURCE_MIN),
## deterministisch nach Hoehe sortiert, mit Mindestabstand ausgeduennt.
func _sources_for_region(region: Vector2i) -> Array:
	if _region_sources.has(region):
		return _region_sources[region]
	var origin := region * RIVER_REGION
	var candidates: Array = []
	for y in RIVER_REGION:
		for x in RIVER_REGION:
			var wc := origin + Vector2i(x, y)
			if get_elevation(wc) >= RIVER_SOURCE_MIN:
				candidates.append(wc)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ea := get_elevation(a)
		var eb := get_elevation(b)
		if ea == eb:
			return a.y < b.y if a.y != b.y else a.x < b.x
		return ea > eb)
	var sources: Array = []
	for cell in candidates:
		if sources.size() >= RIVERS_PER_REGION:
			break
		var far := true
		for s in sources:
			if maxi(absi(cell.x - s.x), absi(cell.y - s.y)) < RIVER_SOURCE_SPACING:
				far = false
				break
		if far:
			sources.append(cell)
	_region_sources[region] = sources
	return sources

## Verfolgt einen Fluss von [param source] (Weltzelle) im Steilst-Abstieg des
## Hoehenfelds: je Schritt zum tiefsten Nachbarn. Endet bei Meer (Muendung),
## an einer abflusslosen Senke (endorheischer See) oder wenn das Trace-Budget
## MAX_TRACE erschoepft ist. Abwaerts breiter (Bach -> Fluss). Traegt nur Zellen
## der Region [param region_r] in [param out] ein (Breite = max ueber Pfade).
func _trace_river(source: Vector2i, region_r: Vector2i, out: Dictionary) -> void:
	var cell := source
	var prev := source
	var steps := 0
	var visited: Dictionary = {}  # eigener Lauf + Seezellen -> nie zurueckfliessen
	while steps < MAX_TRACE:
		if get_biome(cell) == &"water":
			return  # Muendung ins Meer (Wasserzelle selbst bleibt Wasserbiom)
		if visited.has(cell):
			return  # Sicherheitsnetz gegen Schleifen
		visited[cell] = true
		var w := clampi(1 + steps / WIDEN_EVERY, 1, MAX_WIDTH)
		_record(out, region_r, cell, w, false)
		if w >= 2:  # breite Laeufe seitlich verdicken (senkrecht zur Fliessrichtung)
			var flow := cell - prev
			var perp := Vector2i(-flow.y, flow.x)
			for k in range(1, (w - 1) / 2 + 1):
				_record(out, region_r, cell + perp * k, w, false)
				_record(out, region_r, cell - perp * k, w, false)
		# Tiefster Nachbar, der NICHT schon besucht ist (nach einem See fliesst
		# der Ueberlauf so vom See weg statt zurueck hinein).
		var low := _lowest_neighbor(cell, visited)
		if low == cell or _flow_elevation(low) >= _flow_elevation(cell):
			var lake := _flood_lake(cell, visited)
			for lc in lake["cells"]:
				_record(out, region_r, lc, w, true)
				visited[lc] = true
			steps += lake["cells"].size()
			if not lake["has_spill"]:
				return  # abflusslose Senke -> See ohne Abfluss
			prev = cell
			cell = lake["spill"]
		else:
			prev = cell
			cell = low
		steps += 1

## Tiefster der vier Iso-Seitennachbarn im FLIESSFELD, der noch nicht besucht
## ist (deterministisch). Gibt die Zelle selbst zurueck, wenn keiner frei ist.
func _lowest_neighbor(cell: Vector2i, visited: Dictionary) -> Vector2i:
	var best := cell
	var best_e: float = INF
	for dir in _DIRS4:
		var n: Vector2i = cell + dir
		if visited.has(n):
			continue
		var e := _flow_elevation(n)
		if e < best_e:
			best_e = e
			best = n
	return best

## Flutet eine Senke ab [param pit] bis LAKE_DEPTH ueber Pit-Hoehe (gedeckelt auf
## LAKE_MAX, 4er-BFS, deterministisch), ohne bereits besuchte Zellen. Rueckgabe:
## {cells, has_spill, spill = tiefste unbesuchte Randzelle als Ueberlauf}.
func _flood_lake(pit: Vector2i, visited: Dictionary) -> Dictionary:
	var level := _flow_elevation(pit) + LAKE_DEPTH
	var lake: Dictionary = {pit: true}
	var queue: Array = [pit]
	var head := 0
	var has_spill := false
	var spill := pit
	var spill_e: float = INF
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for dir in _DIRS4:
			var n: Vector2i = c + dir
			if lake.has(n) or visited.has(n):
				continue
			var e := _flow_elevation(n)
			if e <= level and lake.size() < LAKE_MAX:
				lake[n] = true
				queue.append(n)
			elif e > level and e < spill_e:
				spill_e = e
				spill = n
				has_spill = true
	return {"cells": lake.keys(), "has_spill": has_spill, "spill": spill}

## Traegt eine Fluss-/Seezelle in [param out] ein — aber nur, wenn sie in der
## abgefragten Region liegt. Breite = Maximum ueber alle Pfade (reihenfolge-
## unabhaengig); See-Flag ist klebrig.
func _record(out: Dictionary, region_r: Vector2i, cell: Vector2i, width: int, lake: bool) -> void:
	if Vector2i(floori(cell.x / float(RIVER_REGION)), floori(cell.y / float(RIVER_REGION))) != region_r:
		return
	var existing: Variant = out.get(cell)
	if existing == null:
		out[cell] = {"width": width, "lake": lake}
	else:
		existing["width"] = maxi(int(existing["width"]), width)
		if lake:
			existing["lake"] = true

## Zellen des quadratischen Rings mit Radius r um center (deterministisch).
func _ring_cells(center: Vector2i, radius: int) -> Array:
	if radius == 0:
		return [center]
	var cells: Array = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if maxi(absi(dx), absi(dy)) == radius:
				cells.append(center + Vector2i(dx, dy))
	return cells

## JSON -> typisierte Biom-Liste (StringNames, floats gesichert).
func _typed_biome_defs(raw: Dictionary) -> Array:
	var defs: Array = []
	_passable_biomes.clear()
	for key in raw:
		var entry: Dictionary = raw[key]
		var features: Dictionary = {}
		for f in entry.get("features", {}):
			features[StringName(f)] = float(entry["features"][f])
		var decor: Dictionary = {}
		for d in entry.get("decor", {}):
			decor[StringName(d)] = float(entry["decor"][d])
		_passable_biomes[StringName(key)] = bool(entry.get("passable", true))
		defs.append({
			"id": StringName(key),
			"noise_max": float(entry.get("noise_max", 1.0)),
			"features": features,
			"decor": decor,
		})
	return defs
