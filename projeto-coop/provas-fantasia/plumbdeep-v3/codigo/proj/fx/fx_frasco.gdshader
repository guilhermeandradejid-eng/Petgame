// v3, efeitos: frasco de Visgo em voo. Vidro âmbar: miolo escuro de resina, beirada clara (fresnel recortado),
// um brilho pintado fixo e o gargalo mais escuro.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://shaders/comum.gdshaderinc"
varying vec3 wn;
varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	vec3 c = vec3(0.55, 0.26, 0.04);
	c = mix(c, vec3(1.0, 0.68, 0.2), step(0.45, fr));
	c = mix(c, vec3(0.25, 0.1, 0.02), step(0.82, fr));
	float esp = step(0.9, dot(reflect(-V, n), normalize(vec3(-0.4, 1.0, 0.3))));
	c = mix(c, vec3(1.0, 0.95, 0.8), esp);
	ALBEDO = saida(c);
}
