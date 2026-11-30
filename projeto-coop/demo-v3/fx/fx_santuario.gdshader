// v4 SANTUÁRIO (Bênção do Clérigo): área persistente com leitura clara de DENTRO e FORA, sem o círculo de glifos
// dourado do Martelo. Branco quente com verde de vida.
// modo 0 CHÃO (grade de fx.marca, UV 0..1 = disco de raio R): preenchimento claro e liso por dentro (o chão de dentro
//        fica mais claro que o de fora), aro aceso de 2 tons na borda, 6 folhas (vesículas) que giram devagar a partir
//        do centro e um anel de folhinhas no aro; 'prog' abre do centro para a borda, 'some' come por erosão.
// modo 1 MURETA (cilindro aberto em volta, UV.x = ângulo 0..1, UV.y = altura 0..1): cortina de luz baixa em
//        3 degraus que cai para cima, estrias que SOBEM, e 8 PILARES de luz baixos mais altos e claros; 'prog' faz a
//        mureta nascer do chão, 'some' afunda e come.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_add;
#include "res://shaders/comum.gdshaderinc"
uniform int modo = 0;
uniform float prog = 0.0;
uniform float some = 0.0;
uniform float pulso = 0.0;
uniform float forca = 1.0;
uniform float semente = 0.0;
uniform float tempo = 0.0;
uniform float R = 2.8;
uniform float alt_mureta = 0.5;      // fração da altura da malha ocupada pela mureta (o resto é dos pilares)
uniform vec3 cor : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 cor2 : source_color = vec3(0.6, 1.0, 0.62);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
void fragment() {
	vec3 cq = entrada(cor);
	vec3 cv = entrada(cor2);
	vec3 c = cq;
	float a = 0.0;
	if (modo == 0) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float ang = atan(p.y, p.x);
		float px_ = max(fwidth(d), 1e-4);
		float n = vnoise(p * 2.5 * R + semente * 13.0) * 0.6 + vnoise(p * 7.0 * R - semente * 5.0) * 0.4;
		float ra = 0.94 * clamp(prog, 0.0, 1.0);
		float dentro = step(d, ra);
		// preenchimento liso e fraco (lê como "chão abençoado"), mais forte perto da borda
		float fill = dentro * (0.04 + 0.06 * smoothstep(0.45, 0.94, d));
		// aro de 2 tons: faixa larga verde-clara e fio quase branco por dentro
		float aro = step(abs(d - ra + 0.03), 0.03) * step(0.05, prog);
		float fio = (1.0 - smoothstep(px_ * 0.5, px_ * 1.8, abs(d - ra + 0.065))) * step(0.05, prog);
		// 6 folhas (vesículas) do centro para fora, girando devagar
		float giro = tempo * 0.12 + semente;
		float aq = mod(ang + giro + 0.5236, 1.0472) - 0.5236;
		vec2 q = vec2(cos(aq), sin(aq)) * d;
		// vesícula = interseção de dois círculos deslocados para os lados
		float r_f = 0.28 * ra;
		float c1 = length(q - vec2(0.36 * ra, 0.17 * ra));
		float c2 = length(q - vec2(0.36 * ra, -0.17 * ra));
		float folha = step(c1, r_f) * step(c2, r_f) * step(0.08 * ra, d);
		float nervura = step(abs(q.y), 0.006 + px_ * 0.5) * folha;
		// folhinhas no aro (24, alternando por dentro)
		float a24 = mod(ang + giro * 0.5, 0.2618) - 0.1309;
		vec2 q2 = vec2(d - (ra - 0.12), a24 * d);
		float folhinha = step(length(q2 * vec2(1.0, 2.2)), 0.035) * step(0.2, prog);
		float desenho = max(folha * 0.075, folhinha * 0.35);
		a = fill + desenho + aro * 0.45 + fio * 0.85 + nervura * 0.08;
		// branco quente na base; o verde de vida só nas folhas e na faixa do aro
		c = mix(cq, cv, clamp(folha * 0.9 + folhinha * 0.7 + aro * (1.0 - fio) * 0.75, 0.0, 1.0));
		// respira (o pulso da regeneração acende o aro)
		a *= 1.0 + 0.6 * pulso * (aro + fio);
		// some por erosão
		float er = step(some * 1.1, n * 0.9 + 0.08);
		a *= er * forca * smoothstep(1.0, 0.97, d);
		a *= 0.85;
	} else {
		float u = UV.x;
		float y = UV.y;                    // 0 = chão, 1 = topo dos pilares
		float hm = alt_mureta * clamp(prog, 0.0, 1.0);
		// estrias que sobem (ruído rolando para cima) só no corpo
		float n = vnoise(vec2(u * 60.0 + semente * 3.0, y * 4.0 - tempo * 1.6)) * 0.6 + vnoise(vec2(u * 140.0, y * 9.0 - tempo * 2.4)) * 0.4;
		// mureta: 3 degraus que caem para cima (nunca borrão)
		float yy = y / max(hm, 1e-3);
		float corpo = step(yy, 1.0) * (step(yy, 0.3) * 0.45 + step(yy, 0.65) * 0.28 + 0.14);
		corpo *= 0.55 + 0.7 * smoothstep(0.35, 0.8, n);
		// 8 pilares de luz baixos: faixas estreitas mais altas e claras (núcleo branco)
		float k8 = fract(u * 8.0 + 0.0625);
		float lp = abs(k8 - 0.5) * 2.0;     // 0 no meio do pilar
		float hp = clamp(prog, 0.0, 1.0) * (0.9 + 0.1 * sin(tempo * 2.0 + floor(u * 8.0 + 0.0625) * 1.7));
		float pil = step(lp, 0.08) * step(y, hp) * (step(y, hp * 0.55) * 0.5 + 0.5);
		float nucleo = step(lp, 0.025) * step(y, hp * 0.9);
		// cabeça clara da mureta (o "topo" da borda de luz)
		float topo = step(abs(yy - 1.0), 0.06) * step(0.05, prog);
		a = corpo * 0.36 + pil * 0.6 + nucleo * 0.55 + topo * 0.3;
		c = mix(cq, cv, clamp(step(yy, 0.3) * 0.55 * (1.0 - nucleo) + pil * (1.0 - nucleo) * 0.5, 0.0, 1.0));
		a *= 1.0 + 0.5 * pulso;
		// afunda e se come na saída
		float er = step(some * 1.05, n * 0.95 + (1.0 - y) * 0.1);
		a *= er * forca;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		a *= 0.8;
#endif
	}
	if (a < 0.004) discard;
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * a * (1.0 - fg.a));
}
