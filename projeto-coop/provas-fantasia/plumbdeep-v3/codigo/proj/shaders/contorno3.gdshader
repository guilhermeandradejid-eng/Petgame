// Contorno de casca invertida para malha com skinning (passe seguinte do material do corpo). Espessura constante em
// tela, ponderada pelo alfa da cor de vértice (0 no rosto: boca, sobrancelhas). Cor escura própria de cada herói,
// independente da cor do jogador.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float px = 2.4;
uniform float px_ref = 1080.0;
uniform vec3 cor : source_color = vec3(0.09, 0.06, 0.06);
uniform float flash_k = 0.0;
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform float tinge = 0.55;   // r1: o contorno é o tom ESCURO da própria peça (não preto chapado)
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 nv = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float span = abs(ortho ? 2.0 / PROJECTION_MATRIX[1][1] : (-vp.z) * 2.0 / PROJECTION_MATRIX[1][1]);
	vp.xyz += nv * (px / px_ref * span * COLOR.a);
	vp.z += 0.0015;
	POSITION = PROJECTION_MATRIX * vp;
	// a casca não projeta sombra (no passe de sombra a espessura em tela viraria metros)
	if (IN_SHADOW_PASS) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}
void fragment() {
	vec3 a = entrada(texture(tex_albedo, UV).rgb);
	vec3 c = mix(entrada(cor), a * 0.22 + entrada(cor) * 0.35, tinge);
	c = mix(c, vec3(0.45, 0.25, 0.12), 0.35 * flash_k);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, f.rgb, f.a));
}
