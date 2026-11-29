// Anel de impacto: aro desenhado (não um disco), grosso no começo e fino no fim, com quebras de pincel.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0, 0.85, 0.5);
uniform float k = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float larg = mix(0.28, 0.04, k);
	float aro = smoothstep(1.0 - larg - 0.04, 1.0 - larg, r) * (1.0 - smoothstep(0.96, 1.0, r));
	float a = atan(p.y, p.x);
	float quebra = step(0.25, fract(a * 1.9 + k * 0.6 + sin(a * 5.0) * 0.1));
	float e = aro * mix(1.0, quebra, smoothstep(0.2, 0.6, k)) * (1.0 - k * k);
	ALBEDO = saida(entrada(cor) * e * 2.2);
}
