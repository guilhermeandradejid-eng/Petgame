// Casca invertida dos personagens v3 (alfa da cor de vértice = peso). Espessura constante em tela: 3 px nos
// heróis, na cor escura do jogador (como a Wickwain); 3,5 px nos bichos, quase preto-violeta.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform float px = 3.0;
uniform float px_ref = 1080.0;
uniform vec3 cor : source_color = vec3(0.08, 0.05, 0.06);
uniform float flash_k = 0.0;
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	vec4 vp = VIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 nv = normalize((VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float span = abs(ortho ? 2.0 / PROJECTION_MATRIX[1][1] : (-vp.z) * 2.0 / PROJECTION_MATRIX[1][1]);
	float press = 0.85 + 0.3 * h31(floor(VERTEX * 30.0));
	vp.xyz += nv * (px / px_ref * span * COLOR.a * press);
	vp.z += 0.002;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec3 c = mix(entrada(cor), vec3(1.0, 0.95, 0.85), flash_k);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, f.rgb, f.a));
}
