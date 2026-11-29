// v3 r1, efeitos: CHÃO CONSAGRADO da bênção (substitui o decal amarelo chapado). Aditivo a 60%: gradiente radial
// quente (mais forte no centro, some na borda), aro duplo fino, 12 RUNAS que acendem em sequência pelo ângulo
// (atraso por ângulo: a luz corre em volta do círculo) e apagam devagar; tudo some em ~30 quadros.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_add;
#include "res://shaders/comum.gdshaderinc"
uniform float prog = 0.0;      // 0..1 o círculo abre do centro
uniform float runas = 0.0;     // 0..1 a sequência das runas (corre pelo ângulo)
uniform float some = 0.0;      // 0..1 apaga
uniform float tempo = 0.0;
uniform float semente = 0.0;
uniform float R = 1.0;
uniform vec3 cor : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 cor2 : source_color = vec3(1.0, 0.6, 0.25);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
// runa: 3 traços sorteados numa célula (vertical, diagonal, travessa), traço com ponta afinada
float traco(vec2 q, vec2 a, vec2 b, float w) {
	vec2 pa = q - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w * 0.6, w, length(pa - ba * h));
}
float runa(vec2 q, float id) {
	float r = traco(q, vec2(0.0, -0.8), vec2(0.0, 0.8), 0.16);
	r = max(r, traco(q, vec2(0.0, 0.8 - hs(id) * 0.8), vec2(0.6 * sign(hs(id + 1.0) - 0.5), 0.2 - hs(id + 2.0) * 0.6), 0.14));
	r = max(r, traco(q, vec2(-0.5, -0.2 + hs(id + 3.0) * 0.5), vec2(0.5, -0.4 + hs(id + 4.0) * 0.7), 0.13) * step(0.4, hs(id + 5.0)));
	return r;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float r = prog;
	if (d > r * 1.02 || r <= 0.001) discard;
	float u = d / max(r, 0.001);
	// gradiente radial pintado (2 degraus macios)
	float grad = (1.0 - smoothstep(0.0, 1.0, u)) * 0.38 + (1.0 - smoothstep(0.55, 0.62, u)) * 0.12;
	// aro duplo fino
	float aro = (1.0 - smoothstep(0.008, 0.018, abs(u - 0.96))) + (1.0 - smoothstep(0.004, 0.01, abs(u - 0.86))) * 0.7;
	// 12 runas na faixa entre os aros; cada uma acende quando a frente angular passa por ela
	float n = 12.0;
	float a01 = fract((ang + tempo * 0.15) / 6.2831853 + 0.25);
	float idx = floor(a01 * n);
	float ac = (idx + 0.5) / n;
	vec2 q = vec2((a01 - ac) * n * 2.0, (u - 0.91) / 0.045);
	float rn = runa(q * vec2(1.2, 1.0), idx + semente * 13.0) * step(abs(q.x), 1.0) * step(abs(q.y), 1.0);
	float on = smoothstep(ac - 0.02, ac + 0.04, runas * 1.1);
	float pulso = on * (0.55 + 0.45 * exp(-max(runas * 1.1 - ac, 0.0) * 8.0));
	// raios finos que giram no miolo
	float raios = (1.0 - smoothstep(0.012, 0.03, abs(sin((ang - tempo * 0.3) * 4.0)) * u)) * step(0.18, u) * step(u, 0.8) * 0.35;
	float a = grad + aro * 0.9 + rn * pulso * 1.4 + raios * on;
	vec3 c = mix(cor2, cor, clamp(aro + rn, 0.0, 1.0));
	c *= a * 0.6 * (1.0 - some);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * (1.0 - fg.a));
}
