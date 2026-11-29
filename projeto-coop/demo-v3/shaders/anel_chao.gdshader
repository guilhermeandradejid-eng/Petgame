// Anel do jogador no chão: com teste de profundidade (o herói tampa o anel), mas desenhado depois de todos os efeitos (prioridade 40), então nenhum efeito cobre o anel. A seta usa anel.gdshader, sem teste de profundidade.
// jogador com beirada escura e o sinal de forma (círculo, quadrado, triângulo, losango). Também a seta sobre a
// cabeça (modo 1), recortada em 2 tons.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0);
uniform int sinal = 0;
uniform int modo = 0;            // 0 anel no chão; 1 seta sobre a cabeça (billboard)
uniform float altura = 0.0;
float sdf_sinal(vec2 p, int s) {
	if (s == 0) return length(p) - 0.16;
	if (s == 1) return max(abs(p.x), abs(p.y)) - 0.13;
	if (s == 2) { p.y -= 0.03; return max(abs(p.x) * 0.866 + p.y * 0.5, -p.y) - 0.09; }
	return abs(p.x) + abs(p.y) - 0.18;
}
void vertex() {
	if (modo == 1) {
		vec3 c = MODEL_MATRIX[3].xyz;
		float s = length(MODEL_MATRIX[0].xyz);
		vec3 v = c + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 c; float a;
	if (modo == 0) {
		// r2b: anel CONTÍNUO de ~2 px na tela (nada de tracejado/pontilhado), véu interno de 10%, sombra de
		// contato macia e uma cunha de direção pequena na frente; o sinal de forma do jogador fica pequeno na cunha
		float k = 1.0 - clamp(altura * 0.35, 0.0, 0.6);
		p /= k;
		float d = length(p);
		float px_ = max(fwidth(d), 1e-4);
		float ring = 1.0 - smoothstep(px_ * 0.6, px_ * 1.6, abs(d - 0.84));
		float veu = smoothstep(0.86, 0.8, d) * 0.1;
		float sombra = smoothstep(0.62, 0.0, d) * 0.28;
		// cunha: triângulo fino fora do aro, apontando para a frente (+y)
		vec2 q = p - vec2(0.0, 0.9);
		float tri = max(abs(q.x) * 1.6 + (q.y - 0.12) * 1.0, -q.y);
		float cunha = 1.0 - smoothstep(-px_, px_, tri);
		float sg = 1.0 - smoothstep(-px_, px_, sdf_sinal((p - vec2(0.0, 0.62)) * 1.9, sinal));
		vec3 cc = cor * 1.25;
		c = mix(vec3(0.0), cc, clamp(ring + cunha + sg + veu * 3.0, 0.0, 1.0));
		a = clamp(max(max(ring, cunha), sg * 0.9) + veu + sombra * (1.0 - ring), 0.0, 1.0);
	} else {
		// seta para baixo: triângulo com beirada escura e o sinal de forma no meio, em branco
		vec2 q = vec2(p.x, -p.y);
		float tri = max(abs(q.x) * 0.866 + q.y * 0.5, -q.y - 0.55) - 0.32;
		float body = step(tri, 0.0);
		float edge = step(tri, 0.12) * (1.0 - body);
		c = mix(vec3(0.03, 0.03, 0.05), cor * 1.2, body);
		a = max(body, edge * 0.9);
	}
	if (a < 0.01) discard;
	ALBEDO = saida(c);
	ALPHA = a;
}
