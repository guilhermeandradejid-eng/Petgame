// v4, efeitos: o MARTELO SAGRADO (malha feita por código em fx.gd: cabeça octogonal com chanfros, faixa de runas e
// aros; cabo octogonal com pegas, colar e pomo). Ouro em 3 tons chapados por degrau de luz, borda branca por fresnel,
// RUNAS na faixa central que pulsam (UV.x dá a volta na faixa) e DESFAZ: se dissolve de baixo para cima por erosão com
// beirada acesa, soltando a luz. COLOR.r da malha = região (0 cabeça, 0,33 faixa, 0,66 cabo, 1 aros e pomo).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float brilho = 0.0;     // 0..1 clarão do impacto
uniform float runas = 1.0;      // 0..1 as runas acesas
uniform float desfaz = 0.0;     // 0..1 dissolve
uniform float tempo = 0.0;
uniform float altura = 2.4;     // altura da malha (para a varredura do desfaz)
varying vec3 wn;
varying vec3 wp;
varying vec3 lp;
varying float reg;
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float traco(vec2 q, vec2 a, vec2 b, float w) {
	vec2 pa = q - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return step(length(pa - ba * h), w);
}
float runa(vec2 q, float id) {
	float r = traco(q, vec2(0.0, -0.62), vec2(0.0, 0.62), 0.12);
	r = max(r, traco(q, vec2(0.0, 0.62 - hs(id) * 0.6), vec2(0.46 * sign(hs(id + 1.0) - 0.5), 0.15 - hs(id + 2.0) * 0.45), 0.11));
	r = max(r, traco(q, vec2(-0.4, -0.15 + hs(id + 3.0) * 0.4), vec2(0.4, -0.3 + hs(id + 4.0) * 0.55), 0.1) * step(0.35, hs(id + 5.0)));
	return r;
}
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
	reg = COLOR.r;
}
void fragment() {
	// desfaz: de baixo para cima, com o ruído rasgando a frente
	float nz = vnoise3(lp * 6.0) * 0.65 + vnoise3(lp * 15.0 + 2.0) * 0.35;
	float s = lp.y / altura;
	float lim = desfaz * 1.5 - 0.25;
	float frente = s * 0.7 + nz * 0.45;
	if (desfaz > 0.0 && frente < lim) discard;
	float beira = desfaz > 0.0 ? 1.0 - smoothstep(0.0, 0.06, frente - lim) : 0.0;
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	if (dot(n, V) < 0.0) n = -n;
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	float lam = dot(n, normalize(vec3(-0.35, 1.0, 0.45)));
	// ouro em 3 tons; o cabo é mais claro (marfim dourado), os aros e o pomo quase brancos
	// (tons lineares: o ouro chega saturado na tela; o martelo NÃO soma as luzes de efeito, ele é a fonte delas)
	vec3 escuro = vec3(0.16, 0.05, 0.008);
	vec3 corpo = vec3(0.86, 0.38, 0.05);
	vec3 claro = vec3(1.0, 0.72, 0.28);
	if (reg > 0.5 && reg < 0.8) { escuro = vec3(0.22, 0.1, 0.03); corpo = vec3(0.8, 0.55, 0.25); claro = vec3(1.0, 0.86, 0.6); }
	if (reg > 0.8) { corpo = vec3(1.0, 0.6, 0.14); claro = vec3(1.0, 0.85, 0.5); }
	vec3 c = mix(escuro, corpo, step(-0.2, lam));
	c = mix(c, claro, step(0.5, lam));
	c = mix(c, vec3(1.0, 0.9, 0.65), step(0.68, fr) * 0.7);
	c = mix(c, escuro * 0.6, step(0.93, fr));
	// faixa de runas: 8 glifos em volta, que pulsam correndo pela faixa
	if (reg > 0.2 && reg < 0.5) {
		float i = floor(UV.x * 8.0);
		vec2 q = vec2(fract(UV.x * 8.0) * 2.0 - 1.0, UV.y * 2.0 - 1.0) * vec2(1.3, 1.25);
		float rn = runa(q, i + 3.0);
		float pul = 0.6 + 0.4 * pow(fract(UV.x - tempo * 0.8), 3.0);
		c = mix(c * 0.55, c, 1.0 - rn);
		c = mix(c, vec3(1.0, 0.9, 0.6) * (1.0 + 0.6 * pul), rn * runas);
	}
	c = mix(c, vec3(1.0, 0.92, 0.7) * 1.3, brilho);
	c = mix(c, vec3(1.0, 0.75, 0.3) * 1.6, beira);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
}
