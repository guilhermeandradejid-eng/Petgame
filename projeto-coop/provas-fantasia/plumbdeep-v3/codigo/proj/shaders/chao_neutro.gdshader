// Chão neutro escuro de pedra (palco de teste dos personagens): lajes largas com variação pintada e frestas.
shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/comum.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = vnoise(p * 1.3) * 0.6 + vnoise(p * 4.1) * 0.3 + vnoise(p * 11.0) * 0.1;
	vec2 g = p * 0.55 + vec2(vnoise(p * 0.5) * 0.15);
	vec2 c = abs(fract(g) - 0.5);
	float fresta = smoothstep(0.485, 0.498, max(c.x, c.y));
	vec3 base = mix(vec3(0.045, 0.047, 0.055), vec3(0.075, 0.074, 0.08), n);
	base *= 0.92 + 0.16 * vnoise(floor(g) * 3.7);
	base = mix(base, vec3(0.03, 0.03, 0.035), fresta * 0.45);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	EMISSION = base * 0.25;
}
