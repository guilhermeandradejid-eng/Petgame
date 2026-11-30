// v3 combate: GELO que cobre um corpo (material_overlay de qualquer malha, sem mexer no shader do personagem).
// Dois usos: a CASCA DE GELO no aliado (fina, translúcida, isola o raio da Corrente) e o BLOCO de gelo no inimigo
// congelado (grosso, quase opaco). A casca é INFLADA pela normal e facetada (as normais são quebradas em células,
// cada face reflete de um jeito), com 3 tons (azul profundo no miolo, corpo azul-gelo, borda branca onde a luz
// atravessa), cristais pontudos que crescem para fora, fissuras brancas que aumentam (rachar) e brilhos nítidos.
// 'choque': o raio bate na casca e é absorvido: a casca acende por dentro em branco-azulado e veios correm.
// 'derrete': afina, escorre e some por erosão (gotas).
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_back;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
#endif
#include "res://shaders/comum.gdshaderinc"
uniform vec3 centro = vec3(0.0);
uniform float cobre = 0.0;        // 0..1 o gelo se espalha a partir do impacto
uniform float choque_v = 0.0;     // 0..1 o raio é absorvido
uniform float rachar = 0.0;       // 0..1 fissuras (a casca absorvendo dano)
uniform float derrete = 0.0;      // 0..1 some por erosão
uniform float opaco = 0.0;        // 0 casca translúcida (aliado), 1 bloco (inimigo congelado)
uniform float tempo = 0.0;
uniform float espessura = 0.05;
uniform float tremor = 0.0;
uniform vec3 gelo : source_color = vec3(0.55, 0.85, 1.0);
uniform vec3 fundo_cor : source_color = vec3(0.08, 0.22, 0.42);
varying vec3 wn;
varying vec3 wp;
varying float v_cob;
varying float v_crist;
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float cobertura(vec3 p) {
	vec3 q = p - centro;
	float nz = vnoise3(p * 5.0) * 0.6 + vnoise3(p * 13.0) * 0.4;
	float alcance = cobre * (0.55 + 0.35 * opaco) * (0.8 + 0.4 * nz);
	return 1.0 - smoothstep(alcance * 0.8, alcance, length(q * vec3(1.0, 0.7, 1.0)));
}
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cov = cobertura(p);
	// cristais: células esparsas da superfície estufam bem mais (pontas de gelo para fora)
	vec3 ci = floor(p * 9.0);
	float cr = step(0.88 - 0.04 * opaco, h31(ci));
	float esp = espessura * (1.0 + 0.5 * opaco) * cov * (0.6 + 0.5 * vnoise3(p * 11.0) + 1.1 * cr) * (1.0 - 0.6 * derrete);
	esp *= 1.0 + tremor * 0.4 * sin(tempo * 50.0 + p.y * 14.0);
	vec3 off = n * esp;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	wn = n;
	wp = p + off;
	v_cob = cov;
	v_crist = cr;
}
void fragment() {
	if (v_cob < 0.5) discard;
	// derrete: some por erosão de baixo para cima e em gotas
	if (derrete > 0.0 && step(derrete, vnoise3(wp * 6.0 + 1.7) * 0.85 + 0.08 + clamp(wp.y * 0.0, 0.0, 0.0)) < 0.5) discard;
	// facetas: normal quebrada por célula (cada face é um plano com um desvio sorteado)
	vec3 cel = floor(wp * 7.0);
	vec3 jit = vec3(h31(cel), h31(cel + 7.1), h31(cel + 3.7)) - 0.5;
	vec3 n = normalize(normalize(wn) + jit * 0.9);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float ndv = clamp(dot(normalize(wn), V), 0.0, 1.0);
	float fr = 1.0 - ndv;
	vec3 L = normalize(vec3(-0.3, 1.0, 0.35));
	float lam = dot(n, L);
	vec3 corpo = gelo;
	vec3 beira = mix(gelo, vec3(0.95, 0.99, 1.0), 0.75);
	vec3 c = mix(fundo_cor, corpo, step(0.0, lam) * 0.65 + step(0.4, fr) * 0.35);
	c = mix(c, beira, step(0.6, fr) * (1.0 - 0.45 * opaco));
	c = mix(c, fundo_cor * 0.7, step(0.9, fr));                       // contorno escuro do próprio tom
	// faces que pegam a luz: degrau claro (gelo lapidado)
	c = mix(c, beira * 1.1, step(0.78, lam) * 0.55);
	// cristais pontudos: mais claros
	c = mix(c, beira * 1.15, v_crist * 0.5);
	// fissuras brancas (aumentam com 'rachar' e no bloco do congelado)
	float fz = abs(vnoise3(wp * 10.0 + 4.0) - 0.5);
	float fiss = step(fz, 0.02 + 0.035 * max(rachar, opaco * 0.35));
	c = mix(c, vec3(0.92, 0.98, 1.0), fiss * clamp(rachar * 1.2 + opaco * 0.3, 0.0, 0.85));
	// brilhos nítidos de verniz
	vec3 R = reflect(-V, n);
	float e1 = step(0.95, dot(R, normalize(vec3(-0.45, 1.0, 0.4))));
	float e2 = step(0.975, dot(R, normalize(vec3(0.6, 0.7, 0.2))));
	float pisca = step(0.985, h31(cel + floor(tempo * 6.0)));
	c = mix(c, vec3(1.0) * 1.3, max(max(e1, e2 * 0.8), pisca * 0.7));
	// choque absorvido: acende por dentro em branco-azulado, veios elétricos sobem
	float vv = abs(fract(wp.y * 4.0 - tempo * 5.0 + vnoise(wp.xz * 6.0) * 1.8) - 0.5);
	float veios = step(vv, 0.05) * step(0.42, vnoise3(wp * 9.0 + tempo * 2.0));
	c = mix(c, mix(gelo * 1.5, vec3(1.0) * 1.6, step(0.5, fr)), choque_v * 0.85);
	c = mix(c, vec3(0.7, 0.95, 1.0) * 1.8, veios * choque_v);
	// derretendo: mais escuro e molhado
	c = mix(c, c * 0.8 + vec3(0.0, 0.02, 0.05), derrete * 0.6);
	c = clarao(c, wp, n);
	float alfa = mix(0.34, 0.82, smoothstep(0.3, 0.85, fr));
	alfa = mix(alfa, 0.78, opaco * 0.6);
	alfa = max(alfa, max(max(e1, e2 * 0.8), fiss * rachar));
	alfa = max(alfa, choque_v * 0.8);
	alfa *= 1.0 - derrete * 0.35;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec3 nv = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 atras = texture(tela, SCREEN_UV + nv.xy * 0.02 * (1.0 - fr)).rgb;
	c = mix(c, atras * mix(vec3(1.0), gelo * 1.3, 0.6), (1.0 - alfa) * 0.85);
	alfa = mix(alfa, 1.0, 0.5);
#endif
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
	ALPHA = alfa;
}
