// v4 SALTO DO JUÍZO: marcas no chão sobre a grade que acompanha o relevo (a mesma de fx.marca), UV 0..1 = disco de raio R.
// modo 0 MARCA DE POUSO: mira dourada que se fecha enquanto o Clérigo está no ar (aro grosso + 4 cunhas que apontam
//        para o centro + miolo escuro); 'prog' 0..1 = o voo; pisca mais rápido perto do pouso.
// modo 1 CRATERA: disco afundado (miolo escuro, beira clara virada para a luz, sombra do lado oposto), 9 rachas
//        irregulares que saem dela acesas em brasa dourada ('calor' 1 -> 0 esfria para pedra) e se comem ('some').
// Formas chapadas com beirada escura do próprio tom, 2-3 tons, sem borrão (linguagem de fx.gd).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
#include "res://shaders/comum.gdshaderinc"
uniform int modo = 0;
uniform float prog = 0.0;
uniform float calor = 1.0;
uniform float some = 0.0;
uniform float semente = 0.0;
uniform float tempo = 0.0;
uniform float R = 1.0;
uniform vec3 cor : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 cor2 : source_color = vec3(0.34, 0.32, 0.3);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float lnz(float x) { float i = floor(x); return mix(hs(i), hs(i + 1.0), fract(x)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float px_ = max(fwidth(d), 1e-4);
	vec3 cor_l = entrada(cor);
	vec3 cor2_l = entrada(cor2);
	vec3 c = cor_l;
	float a = 0.0;
	if (modo == 0) {
		// mira: o aro começa largo (0,95) e fecha até 0,55; as cunhas correm para dentro; gira devagar
		float u = clamp(prog, 0.0, 1.0);
		float ra = mix(0.95, 0.55, u * u * (3.0 - 2.0 * u));
		float w = mix(0.05, 0.085, u);
		float aro = step(abs(d - ra), w);
		float beira = step(abs(d - ra), w + 0.03) * (1.0 - aro);
		// 4 cunhas (triângulos) apontando para o centro, logo dentro do aro
		float giro = tempo * 0.6 + semente;
		float aq = mod(ang + giro + 0.7854, 1.5708) - 0.7854;
		float r0 = ra - 0.05;
		float tri = step(d, r0) * step(r0 - 0.3, d) * step(abs(aq) * d, (d - (r0 - 0.3)) * 0.42);
		float tri_b = step(d, r0 + 0.02) * step(r0 - 0.34, d) * step(abs(aq) * d, (d - (r0 - 0.34)) * 0.42 + 0.025) * (1.0 - tri);
		// miolo: ponto e cruz finos no lugar exato do pouso
		float cruz = step(min(abs(p.x), abs(p.y)), 0.018) * step(d, 0.16);
		float ponto = step(d, 0.05);
		float pisca = 0.75 + 0.25 * step(0.5, fract(tempo * mix(2.0, 9.0, u)));
		float fundo = step(d, ra) * 0.16 * u;
		a = max(max(aro, tri), max(cruz, ponto)) * pisca;
		c = mix(cor_l, mix(cor_l, vec3(1.0, 0.97, 0.88), 0.55), step(abs(d - ra), w * 0.4));
		// beirada escura do próprio tom (lê em cima do chão claro da Ruína) e o miolo escurecido do disco
		if (a < 0.5) {
			float bb = max(beira, tri_b);
			a = max(bb * 0.8, fundo);
			c = mix(cor_l * vec3(0.16, 0.12, 0.08), vec3(0.0), 1.0 - bb);
		}
		a *= smoothstep(1.0, 0.96, d);
	} else {
		// cratera: miolo afundado com 2 tons + beira de pedra levantada
		float n = vnoise(p * 3.0 * R + semente * 17.0) * 0.6 + vnoise(p * 9.0 * R - semente * 3.0) * 0.4;
		float rc = 0.42 * (0.9 + 0.2 * n) * clamp(prog * 1.4, 0.0, 1.0);
		float cratera = step(d, rc);
		float beira = step(d, rc * 1.32) * (1.0 - cratera);
		// a luz fria vem de cima e do fundo da tela: beira do lado de lá clara, do lado de cá em sombra
		float lado = dot(normalize(p + 1e-4), normalize(vec2(-0.4, -1.0)));
		vec3 pedra = cor2_l;
		vec3 c_cr = mix(pedra * 0.22, pedra * 0.42, step(0.0, -lado) * step(d, rc * 0.8));
		vec3 c_be = mix(pedra * 0.55, pedra * 1.35 + 0.03, step(0.15, lado));
		// rachas: 9 galhos irregulares (largura afina para a ponta), saem da beira
		float acc = 0.0;
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float a0 = fi * 0.698 + (hs(semente + fi) - 0.5) * 0.5;
			float len = (0.75 + 0.25 * hs(semente * 3.0 + fi)) * clamp(prog, 0.0, 1.0);
			float off = (lnz(d * 7.0 + fi * 5.0 + semente) - 0.5) * 0.34 + (lnz(d * 21.0 + fi * 2.0) - 0.5) * 0.1;
			float da = abs(mod(ang - a0 - off + 3.14159265, 6.2831853) - 3.14159265) * d;
			float w = 0.075 * (1.0 - d / max(len, 0.01)) * step(d, len) * step(rc * 0.9, d);
			acc = max(acc, step(da, max(w, px_ * 0.6 * step(d, len) * step(rc * 0.9, d))));
		}
		float brasa = acc * step(0.05, calor);
		vec3 c_ra = mix(pedra * 0.12, mix(cor_l, vec3(1.0, 0.96, 0.8), 0.4 * calor), calor);
		c = cratera > 0.5 ? c_cr : (beira > 0.5 ? c_be : c_ra);
		a = max(max(cratera * 0.92, beira * 0.85), acc * 0.95);
		// brilho dourado no fundo da cratera enquanto está quente
		c = mix(c, cor_l * 1.1, cratera * step(d, rc * 0.45) * step(0.4, calor) * 0.6);
		// some por erosão (ruído), de fora para dentro
		float er = step(some * 1.1, n * 0.85 + 0.1 + (1.0 - d) * 0.15);
		a *= er * smoothstep(1.0, 0.95, d);
		if (brasa > 0.5 && cratera < 0.5 && beira < 0.5) {
			c = c_ra;
		}
	}
	if (a < 0.02) discard;
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
	ALPHA = a;
}
