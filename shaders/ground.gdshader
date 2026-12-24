shader_type canvas_item;
// Boden der Welt in einem Durchgang: liest je Zelle Untergrund und Wegmaske aus
// einer umlaufenden Zellkarte, verzerrt die Zellgrenzen organisch und zeichnet
// Ufer, Schaum und bewegtes Wasser. Alles auf ganze Weltpixel gerastert (Pixelart).

uniform sampler2DArray grounds : filter_nearest_mipmap, repeat_enable;
uniform sampler2D cells : filter_nearest, repeat_enable;  // R = Schicht, G = Wegmaske (Bit 4 = Weg)
uniform sampler2D warp : filter_linear, repeat_enable;    // kachelbares Rauschen
uniform vec2 tile_size = vec2(128.0, 64.0);
uniform vec2 cell_origin;                                 // Pixelmitte der Zelle (0,0)
uniform int water_layer = 13;
uniform int dirt_layer = 11;

const float MAP = 256.0;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Weltpixel -> gebrochene Zellkoordinate
vec2 to_cell(vec2 p) {
	vec2 q = (p - cell_origin) / (tile_size * 0.5);
	return vec2(q.x + q.y, q.y - q.x) * 0.5;
}

vec2 fetch(vec2 cell) {
	return floor(texelFetch(cells, ivec2(mod(floor(cell + 0.5), MAP)), 0).rg * 255.0 + 0.5);
}

vec2 wobble(vec2 p) {
	vec2 a = texture(warp, p / (tile_size.x * 3.3)).rg - 0.5;
	vec2 b = texture(warp, p / (tile_size.x * 0.76)).gr - 0.5;
	return a * 1.0 + b * 0.42;
}

bool is_water(vec2 p) {
	return int(fetch(to_cell(p) + wobble(p)).r) == water_layer;
}

vec3 ground_color(int layer, vec2 p) {
	return texture(grounds, vec3(p / 256.0, float(layer))).rgb;
}

// Abstand (in Zellen) zum Wegenetz innerhalb der Zelle; gross = kein Weg
float path_distance(vec2 c) {
	vec2 center = floor(c + 0.5);
	int mask = int(fetch(center).g);
	if (mask < 16) return 9.0;
	vec2 d = c - center;
	float best = length(d);
	if ((mask & 1) != 0) best = min(best, length(d - vec2(0.0, -clamp(-d.y, 0.0, 0.5))));
	if ((mask & 2) != 0) best = min(best, length(d - vec2(clamp(d.x, 0.0, 0.5), 0.0)));
	if ((mask & 4) != 0) best = min(best, length(d - vec2(0.0, clamp(d.y, 0.0, 0.5))));
	if ((mask & 8) != 0) best = min(best, length(d - vec2(-clamp(-d.x, 0.0, 0.5), 0.0)));
	return best;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	vec2 bend = wobble(p);
	int layer = int(fetch(to_cell(p) + bend).r);
	vec3 col;
	if (layer == water_layer) {
		float t = floor(TIME * 5.0) / 5.0;
		vec2 drift = floor(vec2(t * 5.0, t * 2.0));
		col = ground_color(water_layer, p + drift);
		// Uferabstand ueber zwei Ringe: Schaumkante, dann Flachwasser
		float near = 0.0;
		float mid = 0.0;
		float wave = 2.0 * sin(TIME * 1.4 + bend.x * 14.0);
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			vec2 dir = vec2(cos(a), sin(a) * 0.5);
			near += is_water(p + dir * (8.0 + wave)) ? 0.0 : 1.0;
			mid += is_water(p + dir * 40.0) ? 0.0 : 1.0;
		}
		col = mix(col, vec3(0.36, 0.66, 0.72), min(mid * 0.11, 0.55));
		if (near > 0.0) col = mix(col, vec3(0.86, 0.94, 0.93), 0.8);
		// Glitzer: seltene kurze Lichtstriche
		float g = texture(warp, (p * vec2(1.0, 2.6) + drift * 2.0) / 150.0).r * texture(warp, (p * vec2(1.0, 3.0) - drift * 1.5) / 83.0).g;
		if (g > 0.47) col += 0.13;
	} else {
		col = ground_color(layer, p);
		// Uferboeschung: Land direkt ueber dem Wasser bekommt eine dunkle Kante
		if (is_water(p + vec2(0.0, 6.0))) col *= 0.72;
		else if (is_water(p + vec2(0.0, 13.0))) col = mix(col, ground_color(dirt_layer, p), 0.6);
		// Hoehere Grasnarbe wirft an Untergrundwechseln einen schmalen Schatten
		else if (int(fetch(to_cell(p - vec2(0.0, 3.0)) + bend).r) != layer) col *= 0.88;
		float d = path_distance(to_cell(p) + bend * 0.32);
		if (d < 0.19) col = ground_color(dirt_layer, p) * 1.06;
		else if (d < 0.225) col = mix(ground_color(dirt_layer, p), col, 0.45) * 0.84;
	}
	COLOR = vec4(col, 1.0) * COLOR;
}
