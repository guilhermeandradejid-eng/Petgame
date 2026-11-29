// v3 r1, efeitos: clarão no alvo atingido (material_overlay). ADITIVO e sombreado: soma um branco-quente
// com lambert de cima-frente e uma borda de ~2 px; a forma e a sombra do personagem continuam lendo (nada de
// silhueta branca chapada, que lê como material faltando).
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_add;
#include "res://shaders/comum.gdshaderinc"
uniform float forca = 0.0;
uniform vec3 tom : source_color = vec3(1.0, 0.85, 0.6);
varying vec3 wn;
varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (forca <= 0.01) discard;
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	float lam = 0.25 + 0.75 * clamp(dot(n, normalize(vec3(0.2, 0.9, 0.0) + V * 0.6)), 0.0, 1.0);
	vec3 c = entrada(tom) * (lam * 0.08 + smoothstep(0.6, 0.78, fr) * 0.2);
	ALBEDO = saida(c * clamp(forca, 0.0, 1.0));
}
