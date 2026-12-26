// Leuchtende Flaeche aus wandernden Schriftzeichen: Bildschirme, Schriftwaende, Hologramme
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, shadows_disabled;

uniform sampler2D zeichen : filter_linear_mipmap, repeat_disable;
uniform vec4 farbe : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec2 felder = vec2(30.0, 16.0);
uniform float licht = 1.0;
uniform float grund = 0.05;
uniform float versatz = 0.0;
uniform float rund = 0.0;

float zufall(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = UV * felder;
	vec2 z = floor(q), l = fract(q);
	float zeile = z.y + versatz;
	float lauf = floor(TIME * (0.6 + zufall(vec2(zeile, 1.0)) * 2.2));
	// jede Zeile ist verschieden lang und wird fortlaufend neu geschrieben
	float laenge = 0.25 + 0.75 * zufall(vec2(zeile, floor(TIME * 0.25 + zufall(vec2(zeile, 5.0)) * 4.0)));
	float da = step(z.x / felder.x, laenge) * step(0.18, zufall(z + vec2(versatz, lauf * 0.13)));
	float hell = zufall(z * 1.7 + vec2(lauf * 0.31, versatz));
	float nr = 1.0 + floor(hell * 12.9);
	float g = texture(zeichen, vec2((nr + clamp(l.x, 0.03, 0.97)) / 14.0, l.y)).a * da;
	float maske = 1.0;
	if (rund > 0.5) {
		float r = length(UV - 0.5) * 2.0;
		maske = smoothstep(1.0, 0.6, r);
	}
	ALBEDO = farbe.rgb * (g * (0.3 + hell) * licht + grund) * maske;
}
