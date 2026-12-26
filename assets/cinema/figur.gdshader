// GLYPHENKRIEG – Oberflaeche der Filmfiguren (Haut, Stoff, Haar, Augen).
// Kann eine Figur teilweise in wandernde Schriftzeichen aufloesen (raster)
// oder als Hologramm zeigen (holo).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;

uniform sampler2D farbe_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D zeichen : filter_linear_mipmap, repeat_disable;
uniform float zeichen_zahl = 14.0;
uniform vec4 farbton : source_color = vec4(1.0);
uniform float rauheit = 0.6;
uniform float glanz = 0.5;
uniform float normal_kraft = 0.0;
uniform float poren = 0.0;           // feine Unebenheit auf Haut und Stoff
uniform float poren_dichte = 900.0;
uniform float streulicht = 0.0;      // Licht dringt in die Haut ein
uniform bool freistellen = false;    // Haare, Brauen, Wimpern
uniform bool nur_form = false;       // Textur liefert nur den Umriss, Farbe kommt aus farbton
uniform float bart = 0.0;            // Bartschatten auf der Haut (Maske in COLOR)
uniform vec4 bartfarbe : source_color = vec4(0.1, 0.1, 0.1, 1.0);
uniform float schicht = 0.0;         // > 0: diese Flaeche ist eine Schicht Barthaar
uniform float schicht_hoehe = 0.0;
uniform float saettigung = 1.0;
uniform float hell_min = 0.0;        // dunkelt helle Stoffteile (Hemd, Krawatte) ab, wenn > 0

uniform float raster = 0.0;          // 0 = Mensch, 1 = nur noch Zeichen
uniform float raster_seite = 1.0;    // 1 = von der linken Koerperseite her, 0 = ueberall
uniform vec4 raster_farbe : source_color = vec4(0.35, 1.0, 0.3, 1.0);
uniform float holo = 0.0;
uniform vec4 holo_farbe : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float zelle = 0.0052;        // Groesse eines Zeichens in Metern

uniform float relief = 0.0;          // Zeichen folgen Licht und Form (Gesicht von AXIOM)
uniform float halsende = -1.0;       // darunter loest sich die Figur auf

// Anzug-Muster fuer Figuren ohne eigene Stofftextur
uniform bool anzug = false;
uniform vec4 linien_farbe : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float linien_licht = 1.5;
uniform vec4 besatz : source_color = vec4(0.5, 0.5, 0.55, 1.0);

float zufall(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rauschen(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(zufall(i), zufall(i + vec2(1, 0)), f.x), mix(zufall(i + vec2(0, 1)), zufall(i + vec2(1, 1)), f.x), f.y);
}

float zeichen_maske(vec2 ort, float takt, out float hell) {
	vec2 z = floor(ort), l = fract(ort);
	float t = floor(TIME * takt + zufall(z) * 7.0);
	hell = zufall(z + t * 0.37);
	float nr = 2.0 + floor(hell * 11.9);
	return texture(zeichen, vec2((nr + clamp(l.x, 0.02, 0.98)) / zeichen_zahl, 1.0 - l.y)).a;
}

void vertex() {
	VERTEX += NORMAL * schicht_hoehe * smoothstep(0.1, 0.8, COLOR.r) - vec3(0.0, schicht_hoehe * schicht * 0.5, 0.0) * step(0.001, schicht);
}

void fragment() {
	vec4 t = texture(farbe_tex, UV);
	if (nur_form) {
		t.rgb = vec3(1.0);
	}
	if (hell_min > 0.0) {
		float h = max(t.r, max(t.g, t.b));
		t.rgb *= mix(1.0, 0.12, smoothstep(hell_min, hell_min + 0.06, h));
	}
	vec3 c = t.rgb * farbton.rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saettigung);
	float a = freistellen ? t.a : 1.0;
	float r = rauheit;
	if (bart > 0.0) {
		vec2 h = UV2 * vec2(1500.0, 1100.0);
		float haar = rauschen(h);
		if (schicht > 0.0) {
			a = smoothstep(0.15, 0.9, COLOR.r) * 1.25 - schicht * 0.75 > 1.0 - haar ? 1.0 : 0.0;
			c = bartfarbe.rgb * (0.45 + 0.8 * schicht) * (0.7 + 0.6 * rauschen(h * 0.3));
		} else {
			c = mix(c, bartfarbe.rgb * 0.6, COLOR.r * bart * (0.45 + 0.5 * haar));
		}
	}
	vec3 leucht = vec3(0.0);

	if (anzug) {
		vec2 q = UV2;
		float x = abs(q.x);
		// Naht vorne, Schulterlinien, waagrechte Paneele
		float naht = smoothstep(0.0016, 0.0008, abs(x - 0.0));
		float seite = smoothstep(0.0022, 0.0012, abs(x - 0.062 - 0.02 * smoothstep(1.0, 1.4, q.y)));
		float quer = smoothstep(0.003, 0.0015, abs(q.y - 1.02)) + smoothstep(0.003, 0.0015, abs(q.y - 1.235 - x * 0.35));
		float feld = step(1.235 + x * 0.35, q.y) + step(0.082, x) * 0.6;
		c = mix(c, besatz.rgb, clamp(feld, 0.0, 1.0));
		c *= 1.0 - 0.75 * clamp(naht + quer, 0.0, 1.0);
		leucht += linien_farbe.rgb * seite * linien_licht;
		r = mix(r, 0.42, clamp(feld, 0.0, 1.0));
	}
	vec3 n = NORMAL;
	if (poren > 0.0) {
		vec2 p = UV * poren_dichte;
		float e = 0.35;
		float h0 = rauschen(p) + 0.5 * rauschen(p * 2.1);
		float hx = rauschen(p + vec2(e, 0.0)) + 0.5 * rauschen((p + vec2(e, 0.0)) * 2.1);
		float hy = rauschen(p + vec2(0.0, e)) + 0.5 * rauschen((p + vec2(0.0, e)) * 2.1);
		n = normalize(n + (TANGENT * (h0 - hx) + BINORMAL * (h0 - hy)) * poren);
		r = clamp(r + (h0 - 0.75) * 0.18, 0.05, 1.0);
	}
	NORMAL = n;
	if (normal_kraft > 0.0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_kraft;
	}

	if (raster > 0.0) {
		vec2 ort = UV2 / vec2(zelle * 0.62, zelle);
		vec2 z = floor(ort);
		float seite = mix(0.5, 0.5 + UV2.x * 7.0, raster_seite);
		float grenze = seite + (rauschen(z * 0.16) - 0.5) * 0.75 + (zufall(z) - 0.5) * 0.12;
		float m = smoothstep(1.0 - raster, 1.0 - raster + 0.02, grenze);
		if (m > 0.0) {
			float hell;
			float g = zeichen_maske(ort, 2.2, hell);
			float tief = smoothstep(1.0 - raster, 1.0 - raster + 0.35, grenze);
			// tief im Raster fehlen einzelne Zellen ganz
			if (!freistellen && zufall(z + 9.0) < tief * 0.22) {
				discard;
			}
			float licht = dot(c, vec3(0.4, 0.5, 0.2));
			c = mix(c, vec3(0.012, 0.02, 0.014), m * mix(0.72, 0.97, tief));
			leucht += raster_farbe.rgb * g * m * (0.35 + hell * 1.5) * (0.45 + 2.2 * licht + 0.7 * tief);
			if (relief > 0.0) {
				float form = pow(clamp(dot(NORMAL, normalize(VIEW + vec3(-0.55, 0.6, 0.0))), 0.0, 1.0), 3.0);
				leucht = raster_farbe.rgb * (g * (0.25 + 0.75 * hell) * (0.12 + 5.0 * form) + 0.08 * form);
				c = vec3(0.004, 0.01, 0.016);
				if (UV2.y < halsende + (zufall(z + 2.0) - 0.3) * 0.12) {
					discard;
				}
			}
			r = mix(r, 0.35, m);
		}
	}
	if (holo > 0.0) {
		vec2 s = FRAGCOORD.xy;
		float zeile = 0.62 + 0.38 * sin(s.y * 1.6 - TIME * 14.0);
		float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
		float licht = dot(c, vec3(0.35, 0.5, 0.15));
		float flacker = 0.86 + 0.14 * step(0.08, zufall(vec2(floor(TIME * 18.0), 3.0)));
		leucht = holo_farbe.rgb * (licht * 2.4 + rand * 0.9 + 0.05) * zeile * flacker * holo;
		c *= 1.0 - holo;
		a *= mix(1.0, 0.55 + 0.35 * rand, holo);
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = glanz;
	EMISSION = leucht;
	SSS_STRENGTH = streulicht * (1.0 - holo);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = holo > 0.0 ? 0.1 : 0.42;
}
