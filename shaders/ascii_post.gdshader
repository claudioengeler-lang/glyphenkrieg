// GLYPHENKRIEG – ASCII-Nachbearbeitung
// Wandelt das fertige 3D-Bild in ein Raster aus Schriftzeichen um.
// Helligkeit waehlt ein Zeichen aus der Rampe, Tiefenkanten werden zu Linien-Zeichen.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D glyph_atlas : source_color, filter_linear;

uniform vec2 cell_size_1080 = vec2(4.5, 7.5); // Pixel pro Zeichen bei 1080p (ca. 425 x 144 Zeichen)
uniform int ramp_count = 10;                // Anzahl Helligkeits-Zeichen im Atlas
uniform int glyph_count = 14;               // Rampe + 4 Kanten-Zeichen ( | / - \ )
uniform float brightness = 1.35;             // Wie schnell helle Zeichen erreicht werden
uniform float color_boost = 2.0;            // Helligkeit der Zeichen
uniform float saturation = 1.6;             // Farbsaettigung der Zeichen
uniform float edge_threshold = 0.06;        // Empfindlichkeit fuer Kanten
uniform float edge_max_distance = 400.0;    // Keine Kanten am Horizont
uniform vec3 background = vec3(0.01, 0.012, 0.02);
uniform float enabled = 1.0;
uniform float opengl_depth = 0.0;          // wird vom Skript gesetzt
uniform sampler2D fog_tex : filter_linear, repeat_disable, hint_default_white; // Nebel des Krieges
uniform float map_half = 100.0;            // halbe Kartenbreite

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0); // Vollbild-Rechteck, unabhaengig von der Kamera
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	// OpenGL (Compatibility) speichert Tiefe 0..1 statt -1..1
	float z = opengl_depth > 0.5 ? d * 2.0 - 1.0 : d;
	vec3 ndc = vec3(uv * 2.0 - 1.0, z);
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return -view.z / view.w;
}

// Nebel des Krieges: 0 = unerforscht, ca. 0.4 = erforscht, 1 = sichtbar
float fog_at(vec2 uv, mat4 inv_proj, mat4 inv_view) {
	float d = texture(depth_tex, uv).r;
	float z = opengl_depth > 0.5 ? d * 2.0 - 1.0 : d;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, z, 1.0);
	vec3 world = (inv_view * vec4(view.xyz / view.w, 1.0)).xyz;
	return texture(fog_tex, (world.xz + map_half) / (2.0 * map_half)).r;
}

void fragment() {
	vec2 vp = VIEWPORT_SIZE;
	// Zellgroesse gilt fuer 1080p und waechst mit der Aufloesung mit,
	// damit 4K gleich viele, aber schaerfere Zeichen zeigt.
	vec2 cell_size = cell_size_1080 * max(vp.y / 1080.0, 1.0);
	vec2 px = SCREEN_UV * vp;
	vec2 cell = floor(px / cell_size);
	vec2 local = fract(px / cell_size);
	vec2 c_uv = (cell + 0.5) * cell_size / vp;
	vec2 step_uv = cell_size / vp;

	// Durchschnittsfarbe der Zelle (5 Proben)
	vec2 q = step_uv * 0.25;
	vec3 col = texture(screen_tex, c_uv).rgb * 0.4
		+ texture(screen_tex, c_uv + vec2(q.x, q.y)).rgb * 0.15
		+ texture(screen_tex, c_uv + vec2(-q.x, q.y)).rgb * 0.15
		+ texture(screen_tex, c_uv + vec2(q.x, -q.y)).rgb * 0.15
		+ texture(screen_tex, c_uv + vec2(-q.x, -q.y)).rgb * 0.15;
	float fog = fog_at(c_uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	col *= fog;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));

	// Kanten aus der Tiefe (Sobel ueber Nachbarzellen)
	mat4 ip = INV_PROJECTION_MATRIX;
	float dc = linear_depth(c_uv, ip);
	float tl = linear_depth(c_uv + step_uv * vec2(-1.0, -1.0), ip);
	float tc = linear_depth(c_uv + step_uv * vec2( 0.0, -1.0), ip);
	float tr = linear_depth(c_uv + step_uv * vec2( 1.0, -1.0), ip);
	float ml = linear_depth(c_uv + step_uv * vec2(-1.0,  0.0), ip);
	float mr = linear_depth(c_uv + step_uv * vec2( 1.0,  0.0), ip);
	float bl = linear_depth(c_uv + step_uv * vec2(-1.0,  1.0), ip);
	float bc = linear_depth(c_uv + step_uv * vec2( 0.0,  1.0), ip);
	float br = linear_depth(c_uv + step_uv * vec2( 1.0,  1.0), ip);
	float gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
	float gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr);
	// Flaechen haben eine im Bild lineare 1/Tiefe -> zweite Ableitung ist dort 0.
	// Nur echte Kanten (Objektgrenzen, Knicke) bleiben uebrig.
	float ic = 1.0 / max(dc, 0.001);
	float lap = (1.0 / max(ml, 0.001) + 1.0 / max(mr, 0.001) + 1.0 / max(tc, 0.001) + 1.0 / max(bc, 0.001) - 4.0 * ic) / ic;
	float mag = abs(lap);

	int idx = int(clamp(lum * brightness, 0.0, 0.999) * float(ramp_count));
	bool edge = mag > edge_threshold && dc < edge_max_distance;
	if (dc < edge_max_distance && fog > 0.08) {
		idx = max(idx, 1); // auch im Schatten bleibt ein Punkt sichtbar
	}
	edge = edge && fog > 0.08;
	if (edge) {
		// Die Kante verlaeuft quer zum Tiefen-Gradienten
		float a = atan(gy, gx);
		float o = mod(a + 3.14159265 / 8.0, 3.14159265);
		int orient = int(floor(o / (3.14159265 / 4.0))); // 0..3
		// 0: Gradient waagrecht -> senkrechte Kante '|'
		// 1: diagonal -> '\'  2: senkrecht -> '-'  3: diagonal -> '/'
		idx = ramp_count + orient;
		lum = max(lum, 0.35);
	}

	vec2 a_uv = vec2((float(idx) + local.x) / float(glyph_count), local.y);
	float mask = texture(glyph_atlas, a_uv).a;

	// Farbe: Farbton der Zelle behalten, kraeftig aufhellen
	vec3 hue = col / max(max(col.r, max(col.g, col.b)), 0.0001);
	vec3 sat = mix(vec3(lum), col, saturation);
	vec3 glyph_col = clamp(sat * color_boost * (0.6 + lum), 0.0, 1.0);
	if (edge) {
		glyph_col = clamp(hue * 0.9 + 0.1, 0.0, 1.0) * mix(0.35, 1.0, fog);
	}

	vec3 ascii = mix(background, glyph_col, mask);
	vec3 raw = texture(screen_tex, SCREEN_UV).rgb * fog;
	ALBEDO = mix(raw, ascii, enabled);
}
