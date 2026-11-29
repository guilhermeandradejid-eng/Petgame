// v3, efeitos: Visgo isolante, resina âmbar que GRUDA no aliado (material_overlay de qualquer malha, sem mexer no
// shader do personagem). A casca é INFLADA pela normal (volume de verdade, mais grossa onde a resina acumula e
// com uma barriga que pende para baixo), opaca, com 3 tons (miolo âmbar escuro, corpo, beirada translúcida clara
// onde a luz atravessa), bolhas presas, dois brilhos nítidos de verniz e fios que escorrem.
// 'choque': a corrente passa POR DENTRO sem ferir: o âmbar acende de dentro para fora e veios azuis correm.
// 'endurece': fosca, mais escura, rachada; 'sumir': cai em lascas.
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, blend_mix, cull_back;
// r1: CASCA TRANSLÚCIDA (alfa ~0,45 no corpo, fresnel âmbar mais denso na borda, refração falsa no PC): a Maga
// continua visível dentro da resina, que é a protagonista do momento.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
#endif
#include "res://shaders/comum.gdshaderinc"
uniform vec3 centro = vec3(0.0);
uniform float base_y = 0.0;
uniform float cobre = 0.0;        // 0..1 a resina se espalha a partir do impacto
uniform float escorre = 0.0;      // 0..1 os fios descem
uniform float choque_v = 0.0;       // 0..1 o choque atravessa
uniform float endurece = 0.0;     // 0..1 seca, escurece e racha
uniform float sumir = 0.0;        // 0..1 as lascas caem
uniform float tempo = 0.0;
uniform float espessura = 0.045;  // metros de resina na parte mais grossa
uniform float tremor = 0.0;       // gelatina: a massa treme no impacto e no choque
uniform vec3 ambar : source_color = vec3(0.95, 0.55, 0.1);
uniform vec3 veio : source_color = vec3(0.55, 0.95, 1.0);
varying vec3 wn;
varying vec3 wp;
varying float v_cob;
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float cobertura(vec3 p) {
	vec3 q = p - centro;
	float nz = vnoise3(p * 6.0) * 0.6 + vnoise3(p * 15.0) * 0.4;
	float alcance = cobre * 0.5 * (0.75 + 0.5 * nz);
	float dentro = 1.0 - smoothstep(alcance * 0.75, alcance, length(q * vec3(1.0, 0.75, 1.0)));
	// fios que escorrem: colunas em volta do corpo, cada uma com o seu comprimento
	float ang = (atan(q.z, q.x) + 3.14159) * 7.0;
	float col = floor(ang);
	float comp = (0.18 + 0.5 * hs(col)) * escorre;
	float larg = 0.3 - 0.18 * clamp(-q.y / max(comp, 0.01), 0.0, 1.0);
	float fio = step(q.y, 0.0) * step(-comp, q.y) * step(abs(fract(ang) - 0.5), larg) * step(0.1, cobre);
	return max(dentro, fio);
}
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float cov = cobertura(p);
	float nz = vnoise3(p * 9.0 + 2.0);
	// volume: mais grosso no meio da mancha, com calombos; a resina pende (barriga para baixo); treme como gelatina
	float esp = espessura * cov * (0.55 + 0.9 * nz) * (1.0 - 0.5 * sumir);
	esp *= 1.0 + tremor * 0.5 * sin(tempo * 40.0 + p.y * 12.0);
	vec3 off = n * esp + vec3(0.0, -1.0, 0.0) * esp * 0.6 * clamp(-n.y + 0.3, 0.0, 1.0);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	wn = n;
	wp = p + off;
	v_cob = cov;
}
void fragment() {
	if (v_cob < 0.5) discard;
	// lascas caindo no fim
	if (sumir > 0.0 && step(sumir, vnoise3(wp * 5.0 + 3.0) * 0.9 + 0.05) < 0.5) discard;
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float ndv = clamp(dot(n, V), 0.0, 1.0);
	float fr = 1.0 - ndv;
	vec3 L = normalize(vec3(-0.3, 1.0, 0.35));
	float lam = dot(n, L);
	// 3 tons: miolo grosso escuro (a luz não atravessa), corpo, beirada clara translúcida (luz que atravessa)
	vec3 fundo = ambar * vec3(0.42, 0.24, 0.12);
	vec3 corpo = ambar;
	vec3 beira = mix(ambar, vec3(1.0, 0.86, 0.45), 0.6);
	vec3 c = mix(fundo, corpo, step(0.0, lam) * 0.7 + step(0.45, fr) * 0.3);
	c = mix(c, beira, step(0.62, fr));
	c = mix(c, fundo * 0.6, step(0.88, fr));                 // contorno escuro do próprio tom
	// bolhas presas (células) com borda clara
	vec3 cel = wp * 26.0;
	vec3 ci = floor(cel);
	float hb = h31(ci);
	float bol = step(0.82, hb) * step(length(fract(cel) - 0.5), 0.22 + 0.12 * hb);
	c = mix(c, beira * 1.1, bol * 0.7 * (1.0 - endurece));
	// verniz: dois brilhos nítidos (forma de vírgula) + fio de luz na beira de cima
	vec3 R = reflect(-V, n);
	float e1 = step(0.93, dot(R, normalize(vec3(-0.45, 1.0, 0.4))));
	float e2 = step(0.975, dot(R, normalize(vec3(0.6, 0.7, 0.2))));
	float topo = step(0.55, n.y) * step(0.5, fr) * step(fr, 0.72);
	c = mix(c, vec3(1.0, 0.97, 0.85) * 1.2, max(max(e1, e2 * 0.8), topo * 0.6) * (1.0 - endurece));
	// choque: acende de dentro para fora (o miolo vira brasa, a beira fica quase branca), veios azuis sobem
	float vv = abs(fract(wp.y * 4.0 - tempo * 4.0 + vnoise(wp.xz * 6.0) * 1.8) - 0.5);
	float veios = step(vv, 0.05) * step(0.42, vnoise3(wp * 9.0 + tempo * 2.0));
	vec3 aceso = mix(ambar * 1.5 + vec3(0.3, 0.12, 0.0), vec3(1.0, 0.92, 0.6) * 1.5, step(0.5, fr));
	c = mix(c, aceso, choque_v * mix(0.5, 1.0, step(0.5, fr)));
	c = mix(c, veio * 1.6, veios * choque_v);
	// endurecida: fosca, mais escura e rachada
	float rach = step(abs(vnoise3(wp * 11.0) - 0.5), 0.035);
	c = mix(c, c * 0.5 + fundo * 0.2, endurece);
	c = mix(c, vec3(0.08, 0.04, 0.01), rach * endurece);
	// luz própria fraca (a resina guarda luz): o miolo nunca fica preto no escuro da caverna
	c = clarao(c, wp, n);
	float alfa = mix(0.42, 0.85, smoothstep(0.35, 0.85, fr));
	alfa = max(alfa, max(max(e1, e2 * 0.8), topo * 0.6) * (1.0 - endurece));
	alfa = mix(alfa, 0.92, endurece * 0.6);
	alfa = max(alfa, choque_v * 0.75);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// refração falsa: o que está atrás (a própria Maga) aparece deslocado pela normal e tingido de âmbar
	vec3 nv = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 atras = texture(tela, SCREEN_UV + nv.xy * 0.018 * (1.0 - fr)).rgb;
	c = mix(c, atras * mix(vec3(1.0), ambar * 1.4, 0.55), (1.0 - alfa) * 0.85);
	alfa = mix(alfa, 1.0, 0.5);
#endif
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
	ALPHA = alfa;
}
