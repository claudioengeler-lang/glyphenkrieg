// Letzter Schritt der Filmsequenzen: Kinobalken, Korn, Randabdunklung, Blitz
// und der Zerfall des Bildes in Schriftzeichen (Uebergang zum Spiel).
shader_type canvas_item;

uniform sampler2D zeichen : filter_linear, repeat_disable;
uniform vec2 groesse = vec2(1920.0, 1080.0);
uniform float balken = 0.0;      // Anteil der Bildhoehe je Balken
uniform float zerfall = 0.0;     // 0 = Film, 1 = verschwunden
uniform float blitz = 0.0;
uniform float korn = 0.035;

float zufall(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	vec3 c;
	// ganz leichter Farbsaum am Rand wie bei einem echten Objektiv
	vec2 m = (uv - 0.5) * dot(uv - 0.5, uv - 0.5) * 0.0045;
	c = vec3(texture(TEXTURE, uv + m).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv - m).b);

	if (zerfall > 0.0) {
		vec2 zelle = vec2(9.0, 15.0) * groesse.y / 1080.0;
		vec2 px = uv * groesse;
		vec2 z = floor(px / zelle);
		float wann = zufall(z) * 0.45 + zufall(floor(z / 7.0)) * 0.3 + 0.1 * uv.y;
		float zu = smoothstep(wann, wann + 0.04, zerfall * 1.25);      // wird Zeichen
		float weg = smoothstep(wann + 0.22, wann + 0.5, zerfall * 1.25); // faellt und verlischt
		vec2 q = px;
		q.y -= weg * weg * zelle.y * 5.0 * (0.4 + zufall(z + 3.0));
		vec2 zq = floor(q / zelle), l = fract(q / zelle);
		vec3 f = texture(TEXTURE, (zq + 0.5) * zelle / groesse).rgb;
		float hell = dot(f, vec3(0.3, 0.59, 0.11));
		float nr = 1.0 + floor(clamp(hell * 1.5 + zufall(zq + floor(TIME * 9.0)) * 0.25, 0.0, 0.99) * 9.0);
		float g = texture(zeichen, vec2((nr + clamp(l.x, 0.03, 0.97)) / 14.0, l.y)).a;
		vec3 schrift = (f * 1.9 + 0.06) * g * (1.0 - weg);
		c = mix(c, schrift, zu);
	}
	c += blitz * vec3(0.55, 0.75, 0.9);
	c *= 1.0 - 0.55 * smoothstep(0.35, 0.95, length((uv - 0.5) * vec2(1.05, 0.95)));
	c += (zufall(uv * groesse * 0.5 + fract(TIME) * 91.0) - 0.5) * korn;
	c *= step(balken, uv.y) * step(uv.y, 1.0 - balken);
	COLOR = vec4(c, 1.0);
}
