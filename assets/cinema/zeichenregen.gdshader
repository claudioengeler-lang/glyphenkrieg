// Fallende Schriftzeichen: Jede Flaeche zeigt ein Zeichen und dreht sich zur Kamera
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, shadows_disabled;

uniform sampler2D zeichen : filter_linear_mipmap, repeat_disable;
uniform vec4 farbe : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float hoehe = 9.0;
varying flat float nr;
varying flat float hell;

void vertex() {
	vec3 ort = MODEL_MATRIX[3].xyz;
	float y = fract(INSTANCE_CUSTOM.x - TIME * (0.03 + 0.07 * INSTANCE_CUSTOM.y));
	ort.y = y * hoehe;
	ort.x += sin(TIME * 0.6 + INSTANCE_CUSTOM.z * 6.28) * 0.18;
	float s = 0.6 + INSTANCE_CUSTOM.w * 0.9;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], vec4(ort, 1.0));
	nr = 2.0 + floor(fract(INSTANCE_CUSTOM.z * 7.0 + floor(TIME * 1.5 + INSTANCE_CUSTOM.w * 9.0) * 0.37) * 11.9);
	hell = (0.25 + INSTANCE_CUSTOM.w) * smoothstep(0.0, 0.05, y) * smoothstep(1.0, 0.9, y);
}

void fragment() {
	float g = texture(zeichen, vec2((nr + clamp(UV.x, 0.03, 0.97)) / 14.0, UV.y)).a;
	// sehr nahe Zeichen ausblenden, damit sie kein Gesicht verdecken
	ALBEDO = farbe.rgb * g * hell * 1.3 * smoothstep(0.9, 2.2, -VERTEX.z);
}
