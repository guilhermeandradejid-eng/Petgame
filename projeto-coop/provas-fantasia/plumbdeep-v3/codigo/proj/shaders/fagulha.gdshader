// Partícula pintada da v3: 'tipo' 0 = faísca (gota alongada quente, núcleo branco), 1 = poeira (tufo de pincel com
// borda recortada e miolo mais denso), 2 = esporo/brasa. Alfa e cor pela cor de vértice; billboard no shader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/comum.gdshaderinc"
uniform int tipo = 0;
uniform float semente = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 c = COLOR.rgb;
	float a = COLOR.a;
	if (tipo == 0) {
		float d = length(p * vec2(1.0, 0.55));
		float e = 1.0 - smoothstep(0.3, 1.0, d);
		float nucleo = 1.0 - smoothstep(0.0, 0.45, d);
		ALBEDO = saida(mix(c * 2.0, vec3(2.4, 2.2, 1.9), nucleo) * e);
		ALPHA = clamp(e * a * 1.5, 0.0, 1.0);
	} else if (tipo == 2) {
		// clarão do contato: estrela de 4 pontas desenhada + miolo redondo
		float r = length(p);
		float ang = atan(p.y, p.x);
		float raio = 0.22 + 0.78 * pow(abs(cos(ang * 2.0)), 18.0) + 0.3 * pow(abs(cos(ang * 2.0 + 0.785)), 30.0);
		float e = 1.0 - smoothstep(raio * 0.6, raio, r);
		float nucleo = 1.0 - smoothstep(0.0, 0.3, r);
		ALBEDO = saida(mix(c * 2.5, vec3(3.0, 2.9, 2.6), nucleo) * e);
		ALPHA = clamp(e * a, 0.0, 1.0);
	} else {
		float r = length(p);
		float ang = atan(p.y, p.x);
		float borda = 0.75 + 0.18 * sin(ang * 5.0 + semente * 7.0) + 0.08 * sin(ang * 11.0 + semente * 3.0);
		float m = 1.0 - smoothstep(borda - 0.12, borda, r);
		float miolo = 1.0 - smoothstep(0.0, borda, r);
		vec3 cc = c * (0.75 + 0.45 * miolo);
		ALBEDO = saida(cc);
		ALPHA = m * a * (0.45 + 0.55 * miolo);
	}
}
